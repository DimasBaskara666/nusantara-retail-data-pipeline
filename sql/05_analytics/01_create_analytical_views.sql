USE NusantaraRetailDW;
GO

CREATE OR ALTER VIEW gold.v_monthly_revenue_growth AS
WITH montly_agg AS (
	SELECT
		d.year,
		d.month,
		d.month_name,
		COUNT(DISTINCT f.transaction_id) total_transactions,
		SUM(f.net_sales_amount) net_revenue,
		SUM(f.gross_profit) gross_profit
	FROM gold.fact_pos_sales f
	INNER JOIN gold.dim_date d
	ON	f.date_key = d.date_key
	GROUP BY d.year, d.month, d.month_name
),
with_prev AS (
	SELECT *,
		LAG(net_revenue) OVER(ORDER BY year,month) prev_month_revenue
	FROM montly_agg
)
SELECT
	year,
	month,
	month_name,
	total_transactions,
	net_revenue,
	gross_profit,
	prev_month_revenue,
	CAST(((net_revenue - prev_month_revenue) / NULLIF(prev_month_revenue, 0)) * 100 AS DECIMAL(10,2)) mom_growth_pct
FROM with_prev;
GO

CREATE OR ALTER VIEW gold.v_pareto_product_analysis AS
WITH product_agg AS (
	SELECT
		p.product_sku,
		p.product_name,
		p.category_name,
		SUM(f.quantity) total_qty_sold,
		SUM(f.net_sales_amount) total_net_revenue,
		SUM(f.gross_profit) total_gross_profit
	FROM gold.fact_pos_sales f
	INNER JOIN gold.dim_product p
	ON f.product_sk = p.product_sk
	GROUP BY p.product_sku, p.product_name, p.category_name
),
pareto_calc AS (
	SELECT *,
		CAST((total_net_revenue / SUM(total_net_revenue) OVER()) * 100 AS DECIMAL(5,2)) revenue_share_pct,
		CAST((SUM(total_net_revenue) OVER(ORDER BY total_net_revenue DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) / SUM(total_net_revenue) OVER()) * 100 AS DECIMAL(5,2)) cumulative_revenue_pct
	FROM product_agg
)
SELECT *,
	CASE
		WHEN cumulative_revenue_pct <= 80.00 THEN 'Top 80% Core'
		ELSE 'Bottom 20% Tail'
	END pareto_class
FROM pareto_calc;
GO

CREATE OR ALTER VIEW gold.v_regional_store_performance AS
SELECT
	s.region_group,
	s.province,
	s.store_format,
	s.store_name,
	COUNT(DISTINCT f.transaction_id) total_transactions,
	SUM(f.net_sales_amount) total_net_revenue,
	SUM(f.gross_profit) total_gross_profit,
	CAST(SUM(f.gross_profit) / NULLIF(SUM(f.net_sales_amount), 0) * 100 AS DECIMAL(5,2)) profit_margin_pct,
	RANK() OVER(PARTITION BY s.region_group ORDER BY SUM(f.net_sales_amount) DESC) regional_rank
FROM gold.fact_pos_sales f
INNER JOIN gold.dim_store s
ON f.store_sk = s.store_sk
GROUP BY s.region_group, s.province, s.store_format, s.store_name;
GO

CREATE OR ALTER VIEW gold.v_holiday_vs_weekday_sales AS
WITH daily_sales AS (
	SELECT
		d.full_date,
		CASE
			WHEN d.is_holiday = 1 THEN 'National Holiday'
			WHEN d.is_weekend = 1 THEN 'Weekend'
			ELSE 'Regular Weekday'
		END day_type,
		COUNT(DISTINCT f.transaction_id) daily_transactions,
		SUM(f.net_sales_amount) daily_revenue
	FROM gold.fact_pos_sales f
	INNER JOIN gold.dim_date d
	ON f.date_key = d.date_key
	GROUP BY d.full_date,
		CASE
			WHEN d.is_holiday = 1 THEN 'National Holiday'
			WHEN d.is_weekend = 1 THEN 'Weekend'
			ELSE 'Regular Weekday'
		END
)
SELECT
	day_type,
	COUNT(*) total_days,
	CAST(AVG(CAST(daily_transactions AS DECIMAL(10,2))) AS DECIMAL(10,2)) avg_daily_transactions,
	CAST(AVG(daily_revenue) AS DECIMAL(18,2)) avg_daily_revenue,
	SUM(daily_revenue) total_revenue
FROM daily_sales
GROUP BY day_type;
GO

--1. MoM
SELECT * FROM gold.v_monthly_revenue_growth
ORDER BY year,month;

--2. Pareto (80/20)
SELECT * FROM gold.v_pareto_product_analysis
ORDER BY total_net_revenue DESC;

--3. performa & ranking toko per wilayah
SELECT * FROM gold.v_regional_store_performance
ORDER BY region_group, regional_rank;

--4. holiday vd weekend vs weekday
SELECT * FROM gold.v_holiday_vs_weekday_sales
ORDER BY avg_daily_revenue DESC;
GO