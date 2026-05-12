
-- E-Commerce Heatlh Momitir — Schema
-- PostgreSQL DDL for the 4 analytical tables

-- Run order:
--   psql -d ecommerce -f schema.sql
--   psql -d ecommerce -f seed.sql
--   psql -d ecommerce -f ecommerce_health_monitor.sql


-- drop in reverse FK order so reruns are idempotent.
drop table if exists order_items cascade;
drop table if exists orders      cascade;
drop table if exists products    cascade;
drop table if exists customers   cascade;

-- customers

create table customers (
    customer_id     serial          primary key,
    full_name       text            not null,
    email           text            not null unique,
    country_code    char(2)         not null,
    city            text,
    signup_at       timestamp       not null,
    is_active       boolean         not null default true,
    customer_tier   text            not null
        check (customer_tier in ('Bronze', 'Silver', 'Gold', 'Platinum')),
    tags            text[],
    profile         jsonb
);

-- products

create table products (
    product_id      serial          primary key,
    sku             text            not null unique,
    product_name    text            not null,
    category        text            not null,
    unit_price      numeric(10,2)   not null check (unit_price >= 0),
    cost_price      numeric(10,2)   not null check (cost_price >= 0),
    is_discontinued boolean         not null default false,
    created_at      timestamp       not null,
    attributes      jsonb,
    tags            text[]
);



-- orders

create table orders (
    order_id          serial        primary key,
    customer_id       integer       not null references customers(customer_id),
    order_number      text          not null unique,
    order_status      text          not null
        check (order_status in ('pending', 'shipped', 'delivered', 'cancelled')),
    payment_method    text          not null
        check (payment_method in ('credit_card', 'paypal', 'bank_transfer', 'crypto')),
    placed_at         timestamp     not null,
    shipped_at        timestamp,
    delivered_at      timestamp,
    shipping_country  char(2)       not null,
    shipping_city     text,
    shipping_address  text,
    notes             text,
    meta              jsonb
);


-- order_items
create table order_items (
    order_item_id   serial          primary key,
    order_id        integer         not null references orders(order_id) on delete cascade,
    product_id      integer         not null references products(product_id),
    quantity        integer         not null check (quantity > 0),
    unit_price      numeric(10,2)   not null check (unit_price >= 0),
    discount_pct    numeric(5,2)    not null default 0 check (discount_pct between 0 and 100),
    line_total      numeric(10,2)   not null check (line_total >= 0)
);


-- Indexes for the analytical queries
create index idx_orders_placed_at        on orders      (placed_at);
create index idx_orders_customer_id      on orders      (customer_id);
create index idx_orders_shipping_country on orders      (shipping_country);
create index idx_order_items_order_id    on order_items (order_id);
create index idx_order_items_product_id  on order_items (product_id);
create index idx_customers_signup_at     on customers   (signup_at);
create index idx_customers_country_code  on customers   (country_code);
create index idx_products_category       on products    (category);
