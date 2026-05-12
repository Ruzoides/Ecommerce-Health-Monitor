--
LAG() compares each month against the previous one so the trend is visible in a single row instead of requiring two passes.
-- E-COMMERCE HEALTH MONITOR
-- "Is this business growing or dying  and why?"
-- Author: Rui Francisco Costa Junior
-- Database: PostgreSQL
-- Tables: customers, orders, order_items, products


-- CHAPTER 1: REVENUE HEALTH
-- Is the business growing?

-- 1A: Monthly revenue trend with growth/decline.
--     It compares every month to the previous one using LAG(), so The trend becomes visible
--     in just one row instead of needing two passes.
-- Dec 2025 was the highest month, with $22,619. January 2026
--          slipped -2.4% and February 2026 fell another -9%. March 2026
--          shows -89% but contains only 3 orders  incomplete month,
--          not a true collapse.
with monthly_revenue as (
    select
        date_trunc('month', o.placed_at)                        as month,
        sum(oi.line_total)                                      as revenue,
        count(distinct o.order_id)                              as total_orders
    from orders as o
    join order_items as oi using(order_id)
    group by date_trunc('month', o.placed_at)
)
select
    month,
    revenue,
    total_orders,
    lag(revenue) over (order by month)                          as prev_month_revenue,
    revenue - lag(revenue) over (order by month)                as difference,
    round(
        (revenue - lag(revenue) over (order by month))
        / nullif(lag(revenue) over (order by month), 0) * 100
    , 2)                                                        as growth_pct,
    case
        when revenue > lag(revenue) over (order by month)       then 'Growth'
        when revenue < lag(revenue) over (order by month)       then 'Decline'
        else                                                         'No Change'
    end                                                         as trend
from monthly_revenue
order by month asc;


-- 1B: Revenue by payment method, with each method's share of total.
--  All four payment methods land within a percentage point of 25%.
--          No concentration risk, but also no clearly preferred rail 
--          unusual for an e-commerce business, which usually skews to one.
select
    o.payment_method,
    count(distinct o.order_id)                                  as total_orders,
    sum(oi.line_total)                                          as total_revenue,
    sum(oi.line_total) * 100
        / (select sum(line_total) from order_items)             as revenue_pct
from orders as o
join order_items as oi using(order_id)
group by o.payment_method
order by total_revenue desc;


-- 1C: Best and worst months ever, ranked.
--  December 2025 ($22,619) is the ceiling. The floor in any full
--          month is February 2026 also the most recent full month, so
--          the trajectory is moving the wrong direction.
with monthly as (
    select
        date_trunc('month', o.placed_at)                        as month,
        sum(oi.line_total)                                      as revenue
    from orders as o
    join order_items as oi using(order_id)
    group by date_trunc('month', o.placed_at)
)
select
    month,
    revenue,
    rank() over (order by revenue desc)                         as best_rank,
    rank() over (order by revenue asc)                          as worst_rank
from monthly
order by revenue desc;


-- CHAPTER 2: CUSTOMER HEALTH
-- Are we keeping our customers?

-- 2A: Customer segmentation RFM style recency bucket + loyalty label.
--  All 100 customers fall in the Recent bucket (ordered within
--          365 days). Top spender is Miguel Correia at $1,498. The base
--          looks healthy on recency, but Chapter 5 reveals nobody comes
--          back for a second order.
with customer_metrics as (
    select
        c.customer_id,
        c.full_name,
        c.customer_tier,
        c.is_active,
        count(distinct o.order_id)                              as total_orders,
        sum(oi.line_total)                                      as total_spending,
        (current_date - max(o.placed_at)::date)::integer        as days_since_order,
        max(o.placed_at)::date                                  as last_order_date
    from customers as c
    join orders as o using(customer_id)
    join order_items as oi using(order_id)
    group by c.customer_id, c.full_name, c.customer_tier, c.is_active
)
select
    customer_id,
    full_name,
    customer_tier,
    is_active,
    total_orders,
    total_spending,
    days_since_order,
    last_order_date,
    case
        when days_since_order <= 365                            then 'Recent'
        when days_since_order <= 730                            then 'Lapsing'
        else                                                         'Lost'
    end                                                         as recency_segment,
    case
        when total_spending > 1000
        and days_since_order <= 365                             then 'Champion'
        when total_spending > 1000                              then 'High Value at Risk'
        when total_spending > 500
        and days_since_order <= 365                             then 'Loyal'
        when total_spending > 500                               then 'Loyal at Risk'
        else                                                         'Promising'
    end                                                         as loyalty_segment
from customer_metrics
order by total_spending desc;


-- 2B: Revenue and customer count per recency segment.
-- 100% of customers and 100% of revenue sit in the Recent bucket.
--          The business is too young to have a Lapsing or Lost cohort 
--          every customer's recency clock is still running.
with customer_metrics as (
    select
        c.customer_id,
        sum(oi.line_total)                                      as total_spending,
        (current_date - max(o.placed_at)::date)::integer        as days_since_order
    from customers as c
    join orders as o using(customer_id)
    join order_items as oi using(order_id)
    group by c.customer_id
),
segmented as (
    select
        customer_id,
        total_spending,
        case
            when days_since_order <= 365                        then 'Recent'
            when days_since_order <= 730                        then 'Lapsing'
            else                                                     'Lost'
        end                                                     as segment
    from customer_metrics
)
select
    segment,
    count(customer_id)                                          as total_customers,
    sum(total_spending)                                         as total_revenue,
    avg(total_spending)                                         as avg_spending,
    sum(total_spending) * 100
        / (select sum(line_total) from order_items)             as revenue_pct
from segmented
group by segment
order by total_revenue desc;


-- 2C: Revenue per customer tier with each tier's share of total.
--  All four tiers contribute ~25% of revenue each. The tier
--          system labels customers but is not currently driving
--          differentiated spending behavior.
select
    c.customer_tier,
    count(distinct c.customer_id)                               as total_customers,
    sum(oi.line_total)                                          as total_revenue,
    avg(oi.line_total)                                          as avg_spending,
    sum(oi.line_total) * 100
        / (select sum(line_total) from order_items)             as revenue_pct
from customers as c
join orders as o using(customer_id)
join order_items as oi using(order_id)
group by c.customer_tier
order by total_revenue desc;


-- CHAPTER 3: PRODUCT PERFORMANCE
-- What is actually making money?

-- 3A: Profit margin per product, ranked inside its category and labeled.
--  Only 3 products clear the 50% margin bar Terra Tshirt in
--          beauty (66%), Pulse Ball in food (62%), and Alpha Headphones
--          in books (53%). At the other end, Orbit Book in electronics
--          (17%), Echo Ball in office (15%) and Luna Chair in food (13%)
--          are actively dragging gross margin down.
with product_metrics as (
    select
        p.product_id,
        p.product_name,
        p.category,
        sum(oi.line_total)                                      as revenue,
        sum(oi.quantity) * p.cost_price                         as total_cost,
        sum(oi.line_total) - sum(oi.quantity) * p.cost_price    as profit,
        (sum(oi.line_total) - sum(oi.quantity) * p.cost_price)
            / nullif(sum(oi.line_total), 0) * 100               as profit_margin,
        sum(oi.quantity)                                        as total_qty_sold
    from products as p
    join order_items as oi using(product_id)
    group by p.product_id, p.product_name, p.category, p.cost_price
)
select
    product_name,
    category,
    revenue,
    total_cost,
    profit,
    round(profit_margin::numeric, 2)                            as profit_margin_pct,
    total_qty_sold,
    rank() over (
        partition by category
        order by profit_margin desc
    )                                                           as category_rank,
    case
        when profit_margin > 50                                 then 'Star Product'
        when profit_margin > 20                                 then 'Average Product'
        else                                                         'Low Margin'
    end                                                         as product_label
from product_metrics
order by profit_margin desc;


-- 3B: Pareto analysis which products drive 80% of revenue.
--  The top 58 products generate 80% of revenue. The remaining
--          long tail can be pruned, repositioned, or used as filler
--          without materially hurting the top line.
with product_revenue as (
    select
        p.product_id,
        p.product_name,
        p.category,
        sum(oi.line_total)                                      as revenue
    from products as p
    join order_items as oi using(product_id)
    group by p.product_id, p.product_name, p.category
),
ranked as (
    select
        product_name,
        category,
        revenue,
        revenue * 100
            / sum(revenue) over ()                              as revenue_pct,
        sum(revenue) over (
            order by revenue desc
            rows between unbounded preceding and current row
        ) * 100 / sum(revenue) over ()                          as cumulative_pct
    from product_revenue
)
select
    product_name,
    category,
    revenue,
    round(revenue_pct::numeric, 2)                              as revenue_pct,
    round(cumulative_pct::numeric, 2)                           as cumulative_pct,
    case
        when cumulative_pct <= 80                               then 'Top 80% Revenue'
        else                                                         'Remaining 20%'
    end                                                         as pareto_group
from ranked
order by revenue desc;


-- 3C: Revenue and profit per category.
--  Categories vary materially in profitability. This is the
--          right unit for merchandising decisions individual SKUs
--          are too granular, the company total is too coarse.
select
    p.category,
    sum(oi.line_total)                                          as total_revenue,
    sum(oi.quantity) * p.cost_price                             as total_cost,
    sum(oi.line_total) - sum(oi.quantity) * p.cost_price        as total_profit,
    round(
        (sum(oi.line_total) - sum(oi.quantity) * p.cost_price)
        / nullif(sum(oi.line_total), 0) * 100
    , 2)                                                        as profit_margin_pct,
    sum(oi.line_total) * 100
        / (select sum(line_total) from order_items)             as category_revenue_pct
from products as p
join order_items as oi using(product_id)
group by p.category, p.cost_price
order by total_profit desc;


-- CHAPTER 4: OPERATIONS HEALTH
-- *** MOST IMPORTANT CHAPTER ***
-- Are we delivering?

-- 4A: Delivery performance per country.
--  This is the headline finding of the project.
--          Five countries BE, MZ, DE, FR, GB show a 0% delivery
--          rate. Only ES (40%), US (40%), IT (30%), NL (30%) and PT
--          (30%) actually deliver, and even those rates are alarming.
--          Customers are paying. Orders are not arriving.
select
    o.shipping_country,
    count(distinct o.order_id)                                  as total_orders,
    count(distinct o.order_id)
        filter (where o.delivered_at is not null)               as delivered_orders,
    count(distinct o.order_id)
        filter (where o.delivered_at is null)                   as undelivered_orders,
    round(
        count(distinct o.order_id)
            filter (where o.delivered_at is not null) * 100.0
            / nullif(count(distinct o.order_id), 0)
    , 2)                                                        as delivery_rate_pct,
    round(
        avg(
            (o.delivered_at::date - o.placed_at::date)
        ) filter (where o.delivered_at is not null)
    , 1)                                                        as avg_days_to_deliver
from orders as o
group by o.shipping_country
order by delivery_rate_pct desc;


-- 4B: Country full performance report revenue, AOV, delivery rate,
--     top customer per country, and a market-size label.
--  Belgium leads the entire business at $9,387 in revenue with
--          a 0% delivery rate. The most valuable customers in the
--          dataset are also the ones receiving nothing. Portugal
--          ($9,315) and Italy ($7,901) round out the top three.
with country_base as (
    select
        o.shipping_country,
        count(distinct o.order_id)                              as total_orders,
        sum(oi.line_total)                                      as total_revenue,
        sum(oi.line_total)
            / nullif(count(distinct o.order_id), 0)             as avg_order_value,
        count(distinct o.order_id)
            filter (where o.delivered_at is not null) * 100
            / nullif(count(distinct o.order_id), 0)             as delivery_rate,
        count(distinct o.customer_id)                           as unique_customers
    from orders as o
    join order_items as oi using(order_id)
    group by o.shipping_country
),
top_customer as (
    select distinct on (o.shipping_country)
        o.shipping_country,
        c.full_name                                             as top_customer,
        sum(oi.line_total)                                      as top_spending
    from customers as c
    join orders as o using(customer_id)
    join order_items as oi using(order_id)
    group by o.shipping_country, c.customer_id, c.full_name
    order by o.shipping_country, sum(oi.line_total) desc
)
select
    cb.shipping_country,
    cb.total_orders,
    cb.total_revenue,
    cb.avg_order_value,
    cb.delivery_rate,
    cb.unique_customers,
    tc.top_customer,
    tc.top_spending,
    case
        when cb.total_revenue > 5000                            then 'Top Market'
        when cb.total_revenue > 2000                            then 'Growth Market'
        else                                                         'Small Market'
    end                                                         as market_label
from country_base as cb
join top_customer as tc
    using(shipping_country)
order by cb.total_revenue desc;


-- CHAPTER 5: CUSTOMER LOYALTY DEEP DIVE
-- Who are our best customers?

-- 5A: Cohort analysis  which signup month produces the best customers?
--  The January 2026 signup cohort has the highest average spend
--          per customer at $748. The November 2025 cohort is lowest at
--          $627. Newer customers are spending more a positive signal
--          that the product or merchandising is improving over time,
--          even as the headline monthly revenue line dips.
with cohorts as (
    select
        c.customer_id,
        date_trunc('month', c.signup_at)                        as cohort_month,
        sum(oi.line_total)                                      as total_spending,
        count(distinct o.order_id)                              as total_orders
    from customers as c
    join orders as o using(customer_id)
    join order_items as oi using(order_id)
    group by c.customer_id, date_trunc('month', c.signup_at)
)
select
    cohort_month,
    count(customer_id)                                          as total_customers,
    sum(total_spending)                                         as cohort_revenue,
    avg(total_spending)                                         as avg_spending_per_customer,
    avg(total_orders)                                           as avg_orders_per_customer
from cohorts
group by cohort_month
order by cohort_month asc;


-- END OF ANALYSIS
