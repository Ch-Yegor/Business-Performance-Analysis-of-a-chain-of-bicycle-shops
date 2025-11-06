/* 1. Monthly metrics: average check, orders, revenue, unique customers
Calculates key monthly KPIs. Uses a calendar CTE to ensure months with no orders are still included. Everything except revenue is calculated for all orders, while revenue is calculated only for delivered orders, which shows us that there was no revenue after 2018-03 despite the presence of orders and customers. */
WITH calendar_months AS (
   	SELECT dates::date AS year_month
    FROM generate_series(
    	date_trunc('month', (SELECT MIN(order_date) FROM orders)),
        date_trunc('month', (SELECT MAX(order_date) FROM orders)),
        interval '1 month') AS dates
),
order_summaries AS (
    SELECT
        o.order_id,
        o.customer_id,
        DATE_TRUNC('month', o.order_date) AS year_month,
        SUM(oi.list_price * oi.quantity * (1 - oi.discount)) AS check_sum,
        o.shipped_date
    FROM orders o
    JOIN order_items oi USING (order_id)
    GROUP BY o.order_id, year_month, o.customer_id
)
SELECT
    cm.year_month,
    ROUND(COALESCE(AVG(os.check_sum), 0), 2) AS avg_check,
    COUNT(DISTINCT os.order_id) AS orders,
    ROUND(COALESCE(SUM(os.check_sum) FILTER (WHERE os.shipped_date IS NOT NULL), 0), 2) AS revenue,
    COUNT(DISTINCT os.customer_id) AS unique_customers
FROM calendar_months cm
LEFT JOIN order_summaries os USING (year_month)
GROUP BY cm.year_month
ORDER BY cm.year_month;


/* 2. Percentage of absent products ordered after 2018-03-31 
Checks the hypothesis that there was no revenue after March 2018-03 due to the absence of ordered products by calculating the percentage of absent products from those ordered. The result disproves the hypothesis. */
WITH ordered AS (
    SELECT DISTINCT
        o.store_id,
        oi.product_id
    FROM orders o
    JOIN order_items oi USING (order_id)
    WHERE o.order_date > '2018-03-31'
)
SELECT
    ROUND(AVG(CASE WHEN st.quantity IS NULL OR st.quantity = 0 THEN 1 ELSE 0 END) * 100, 1) AS zero_stock_qty_percent
FROM ordered o
LEFT JOIN stocks st ON st.store_id = o.store_id AND st.product_id = o.product_id;


/* 3. Staff status
Checks the hypothesis that after 2018-03 there was no revenue due to a lack of labor. The query shows the work status of each employee. The result disproves the hypothesis. */
SELECT staff_id, active FROM staff;


/* 4. First order date by store
Tests the hypothesis that after 2018-03 there was no revenue due to financial problems against the backdrop of the opening of a new store. The query calculates the date of the first order from each store. The result disproves the hypothesis. */
SELECT 
	s.store_name, 
	MIN(o.order_date) AS first_order
FROM stores s
JOIN orders o USING (store_id)
GROUP BY s.store_name;


/* 5. Capital efficiency by stores, categories and brands
Checks the hypothesis that after 2018-03 there was no revenue due to financial problems caused by incorrect calculation of product demand and, consequently, incorrect capital investment. CTE calculates the number of product sales and its remaining stock in each store, taking into account only products delivered before 2018-03 and all products after 2018-03, in order to get an idea of the situation if the chain of stores continues to operate. The main query calculates capital efficiency as sold value divided by total (sold + unsold) value, grouped by store, category, and brand. The results confirm the validity of this hypothesis. */
WITH stock_and_sales_qty_by_store AS (
    SELECT
        p.product_id,
        st.store_id,
        COALESCE(st.quantity, 0) AS stock_qty,
        COALESCE(SUM(oi.quantity) FILTER (WHERE (o.order_date < DATE '2018-04-01' AND o.shipped_date IS NOT NULL)
        	OR o.order_date >= DATE '2018-04-01'), 0) AS sold_qty
   FROM products p
   LEFT JOIN stocks st USING (product_id)
   LEFT JOIN order_items oi USING (product_id)
   LEFT JOIN orders o ON o.order_id  = oi.order_id AND o.store_id = st.store_id
   GROUP by p.product_id, st.store_id, st.quantity
)
SELECT
    s.store_name,
    c.category_name,
    b.brand_name,
    ROUND(100 * SUM(ss.sold_qty * p.list_price) / 
    	NULLIF(SUM((ss.sold_qty + ss.stock_qty) * p.list_price), 0), 0) AS capital_efficiency_percent
FROM stock_and_sales_qty_by_store ss
JOIN products p USING (product_id)
JOIN stores s USING (store_id)
JOIN categories c USING (category_id)
JOIN brands b USING (brand_id)
GROUP BY s.store_name, c.category_name, b.brand_name
ORDER BY s.store_name, c.category_name, b.brand_name;


/* 6. Delivery timeliness–order count regression
Additionally checks whether the lack of profit after 2018-03 is related to the timeliness of order deliveries by stores. The regression model shows how the on-time delivery rate influences next month’s order volume. The shifted self-connection compares the KPI for deliveries in month N with orders in month N+1. The result disproves the hypothesis. */
WITH monthly_orders_and_on_time_rate AS (
  SELECT
    store_id,
    date_trunc('month', order_date) AS year_month,
    COUNT(DISTINCT order_id) AS total_orders,
    AVG(CASE WHEN shipped_date <= required_date THEN 1.0 ELSE 0 END) AS on_time_rate
  FROM orders
  JOIN order_items USING(order_id)
  WHERE order_date <= '2018-04-30'
  GROUP BY 1,2
),
shifted AS (
  SELECT
    m1.store_id,
    m1.year_month,
    m1.on_time_rate,
    m2.total_orders AS next_month_orders
  FROM monthly_orders_and_on_time_rate m1
  LEFT JOIN monthly_orders_and_on_time_rate m2
    ON m1.store_id = m2.store_id
   AND m2.year_month = m1.year_month + interval '1 month'
  WHERE m1.year_month <= '2018-03-31'
)
SELECT
  store_id,
  regr_slope(next_month_orders, on_time_rate) AS slope,
  regr_intercept(next_month_orders, on_time_rate) AS intercept,
  ROUND((regr_r2(next_month_orders, on_time_rate)::numeric * 100), 0) AS r2_percent
FROM shifted
GROUP BY store_id;


/* 7. Revenue by city
Aggregates revenue at the city and state level. */
SELECT
    c.state,
    c.city,
    ROUND(SUM(oi.list_price * oi.quantity * (1 - oi.discount)), 2) AS revenue
FROM customers c
JOIN orders o USING (customer_id)
JOIN order_items oi USING (order_id)
WHERE o.shipped_date IS NOT NULL
GROUP BY c.state, c.city;


/* 8. Order completion by staff
Counts total, completed, and uncompleted orders per staff member and calculates completion rate before 2018-04. */
SELECT
    st.staff_id,
    st.manager_id,
    s.state,
    s.store_name,
    COUNT(o.order_id) AS all_orders,
    COUNT(o.order_id) FILTER (WHERE o.shipped_date IS NOT NULL) AS completed_orders,
    COUNT(o.order_id) FILTER (WHERE o.shipped_date IS NULL) AS uncompleted_orders,
    ROUND(100 * (COUNT(o.order_id) FILTER (WHERE o.shipped_date IS NOT NULL)::numeric 
    	/ NULLIF(COUNT(o.order_id), 0)), 0) AS completion_rate
FROM staff st
JOIN orders o USING (staff_id)
JOIN stores s ON st.store_id = s.store_id
WHERE o.order_date <= '2018-03-31'
GROUP BY st.staff_id, st.manager_id, s.state, s.store_name
ORDER BY st.staff_id;


/* 9. Delivery timeliness by staff
Breaks down the share of early, on-time, late and unshipped orders for each staff member before 2018-04. */
select
	st.staff_id,
    st.manager_id,
	ROUND(100 * (ROUND(AVG(CASE WHEN o.required_date = o.shipped_date THEN 1 ELSE 0 END), 3) + 
		ROUND(AVG(CASE WHEN o.required_date > o.shipped_date THEN 1 ELSE 0 END), 3)), 0) AS early_plus_on_time_rate, 
    ROUND(AVG(CASE WHEN o.required_date = o.shipped_date THEN 1 ELSE 0 END), 3) AS on_time_rate,
    ROUND(AVG(CASE WHEN o.required_date > o.shipped_date THEN 1 ELSE 0 END), 3) AS early_rate,
    ROUND(AVG(CASE WHEN o.required_date < o.shipped_date THEN 1 ELSE 0 END), 3) AS late_rate,
    ROUND(AVG(CASE WHEN o.shipped_date IS NULL THEN 1 ELSE 0 END), 3) AS NULL_rate
FROM orders o
join staff st using (staff_id)
join stores s on s.store_id = s.store_id
where o.order_date <= '2018-03-31'
group by st.staff_id, st.manager_id
ORDER BY st.staff_id;


/* 10. Profitability by staff
Computes revenue generated by each staff member, including actual shipped revenue vs lost (unshipped) revenue before 2018-04. Measures individual financial effectiveness with a revenue completion rate. */
SELECT
    st.staff_id,
    st.manager_id,
    s.state,
    s.store_name,
    SUM(oi.list_price * oi.quantity * (1 - oi.discount)) AS all_revenue,
    ROUND(SUM(oi.list_price * oi.quantity * (1 - oi.discount)) FILTER (WHERE o.shipped_date IS NOT NULL), 2) AS actual_revenue,
    SUM(oi.list_price * oi.quantity * (1 - oi.discount)) FILTER (WHERE o.shipped_date IS NULL) AS lost_revenue,
    ROUND(100 * SUM(oi.list_price * oi.quantity * (1 - oi.discount)) FILTER (WHERE o.shipped_date IS NOT NULL)
        / SUM(oi.list_price * oi.quantity * (1 - oi.discount)), 0) AS revenue_rate
FROM staff st
JOIN orders o USING (staff_id)
JOIN order_items oi USING (order_id)
JOIN stores s ON st.store_id = s.store_id
WHERE o.order_date <= '2018-03-31'
GROUP BY st.staff_id, st.manager_id, s.state, s.store_name
ORDER BY st.staff_id;


/* 11. Discount–average check regression
Tests whether increasing discounts affect the average check value. Performs MONTH-level aggregation before running regression. Regression calculated per store. */
WITH order_level AS (
    SELECT
        o.store_id,
        DATE_TRUNC('month', o.order_date) AS year_month,
        o.order_id,
        AVG(oi.discount) AS order_discount,
        SUM(oi.list_price * oi.quantity * (1 - oi.discount)) AS check_sum
    FROM orders o
    JOIN order_items oi USING (order_id)
    WHERE o.order_date < '2018-05-01'
    GROUP BY o.store_id, year_month, o.order_id
),
monthly AS (
    SELECT
        store_id,
        year_month,
        AVG(order_discount) AS avg_discount,
        AVG(check_sum) AS avg_check
    FROM order_level
    GROUP BY store_id, year_month
)
SELECT
    s.store_name,
    REGR_SLOPE(avg_check, avg_discount) AS slope,
    REGR_INTERCEPT(avg_check, avg_discount) AS intercept,
    ROUND((REGR_R2(avg_check, avg_discount) * 100)::numeric, 0) AS r_squared_percent
FROM monthly
JOIN stores s USING (store_id)
GROUP BY s.store_name
ORDER BY s.store_name;


/* 12. Discount–order count regression
Similar to query 11 but measures the relationship between discounts and number of orders. Regression calculated per store. */
WITH order_level AS (
    SELECT
        o.store_id,
        DATE_TRUNC('month', o.order_date) AS year_month,
        o.order_id,
        AVG(oi.discount) AS order_discount
    FROM orders o
    JOIN order_items oi USING (order_id)
    WHERE o.order_date < '2018-05-01'
    GROUP BY o.store_id, year_month, o.order_id
),
monthly AS (
    SELECT
        store_id,
        year_month,
        AVG(order_discount) AS avg_discount,
        COUNT(order_id) AS order_count
    FROM order_level
    GROUP BY store_id, year_month
)
SELECT
    s.store_name,
    REGR_SLOPE(order_count, avg_discount) AS slope,
    REGR_INTERCEPT(order_count, avg_discount) AS intercept,
    ROUND((REGR_R2(order_count, avg_discount) * 100)::numeric, 0) AS r_squared_percent
FROM monthly
JOIN stores s USING (store_id)
GROUP BY s.store_name
ORDER BY s.store_name;


/* 13. Discount–sales volume (items) regression
Analyzes how discount levels affect the quantity of items sold. Regression calculated per store. */
WITH monthly AS (
    SELECT
        o.store_id,
        DATE_TRUNC('month', o.order_date) AS year_month,
        AVG(oi.discount) AS avg_discount,
        SUM(oi.quantity) AS sum_qty
    FROM orders o
    JOIN order_items oi USING (order_id)
    WHERE o.order_date < '2018-05-01'
    GROUP BY o.store_id, year_month
)
SELECT
    s.store_name,
    REGR_SLOPE(sum_qty, avg_discount) AS slope,
    REGR_INTERCEPT(sum_qty, avg_discount) AS intercept,
    ROUND((REGR_R2(sum_qty, avg_discount) * 100)::numeric, 0) AS r_squared_percent
FROM monthly
JOIN stores s USING (store_id)
GROUP BY s.store_name
ORDER BY s.store_name;


/* 14. Discount-monthly revenue regression
Tests impact of discounts on total monthly revenue (shipped only). Restricted to months before 2018-04. Regression calculated per store. */
WITH monthly AS (
    SELECT
        o.store_id,
        DATE_TRUNC('month', o.order_date) AS year_month,
        AVG(oi.discount) AS avg_discount,
        SUM(oi.list_price * oi.quantity * (1 - oi.discount)) AS monthly_revenue
    FROM orders o
    JOIN order_items oi USING (order_id)
    WHERE o.shipped_date IS NOT NULL AND o.order_date < '2018-04-01'
    GROUP BY o.store_id, year_month
)
SELECT
    s.store_name,
    REGR_SLOPE(monthly_revenue, avg_discount) AS slope,
    REGR_INTERCEPT(monthly_revenue, avg_discount) AS intercept,
    ROUND((REGR_R2(monthly_revenue, avg_discount) * 100)::numeric, 0) AS r_squared_percent
FROM monthly
JOIN stores s USING (store_id)
GROUP BY s.store_name
ORDER BY s.store_name;


/* 15. Revenue by state/store
Aggregates total shipped revenue per store with breakdown by state and store name. Includes only completed (shipped) orders to reflect actual earned revenue. */
SELECT
    s.state,
    s.store_name,
    ROUND(SUM(oi.list_price * oi.quantity * (1 - oi.discount)), 2) AS revenue_sum_by_store
FROM stores s
JOIN orders o USING(store_id)
JOIN order_items oi USING(order_id)
WHERE o.shipped_date IS NOT NULL
GROUP BY s.store_name;