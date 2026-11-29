# E-Commerce Health Monitor

**Is this online retailer growing or shrinking, and why?**

A five-chapter SQL diagnostic in PostgreSQL, with a Tableau dashboard on top. It answers the questions a leadership team would ask on a Monday morning: where the money comes from, who is buying, what is profitable, what is failing, and what to fix first.

![E-Commerce Health Monitor dashboard](dashboard.png)

## Headline findings

- **Revenue peaked in December 2025 (about $22.9K) and has declined since.** February 2026 came in about 10% below January. March 2026 is a partial month with only a few orders, so its drop is not a real collapse.
- **Delivery is the biggest problem.** Only 17 of the 100 orders in the dataset are marked delivered. Belgium is the top revenue market (about $9.4K) yet has no delivered orders at all.
- **Customer tiers don't change behavior.** Bronze, Silver, Gold and Platinum each bring in roughly a quarter of revenue, so the tier system labels customers without driving different spending.
- **Revenue is concentrated in a core range.** 58 products generate 80% of revenue, and the long tail can be pruned or repositioned.
- **Newer customers spend more.** The January 2026 signup cohort averages about $748 per customer, against about $627 for November 2025, even as monthly revenue dips.

## What each chapter answers

| Chapter | Question | Techniques |
|---|---|---|
| 1. Revenue health | Is the business growing? | CTEs, `LAG()` month-over-month growth, `RANK()` |
| 2. Customer health | Are we keeping customers? | RFM-style segmentation, `CASE` labels, tier analysis |
| 3. Product performance | What actually makes money? | Margin per product, window ranking, Pareto (80/20) analysis |
| 4. Operations health | Are we delivering? | `FILTER` aggregates, delivery rate and days-to-deliver per country |
| 5. Customer loyalty | Who are our best customers? | Signup-month cohort analysis |

Every result is written as a comment directly above the query that produced it.

## Files

| File | Purpose |
|---|---|
| `schema.sql` | Table definitions (customers, products, orders, order_items) |
| `seed.sql` | Sample data |
| `ecommerce_health_monitor.sql` | All analyses, in chapter order |
| `E-Commerce Health Monitor.twb` | Tableau workbook |
| `dashboard.png` | Dashboard screenshot |

## How to run it

```bash
createdb ecommerce
psql -d ecommerce -f schema.sql
psql -d ecommerce -f seed.sql
psql -d ecommerce -f ecommerce_health_monitor.sql
```

## About the data

The data is synthetic: 100 customers and their orders from November 2025 to March 2026, generated for this project. The findings show how I approach a business diagnosis, not the performance of a real company.

## Limitations and next steps

- Revenue currently includes cancelled and pending orders. A stricter version would count only completed orders.
- The delivery rate counts every order status in the denominator, and each country has only about ten orders, so the country-level rates are small-sample.
- Next step: rebuild the revenue and delivery metrics on completed orders only and compare them with the figures above.

## Author

Rui Francisco Costa Junior · CS student at SRH Berlin · [GitHub](https://github.com/Ruzoides)
