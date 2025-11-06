# 🚲Business Performance Analysis of a chain of bicycle shops

## Description and Goals
The primary goal of this project was to identify and demonstrate the key metrics that reflect overall business success. During the analysis, it was discovered that the business had ceased operations at a certain point, leading to the secondary goal — to investigate the causes of the shutdown. The findings from both goals can serve as a foundation for restructuring the business or guiding similar ventures in the future. 

## Data
A relational database divided into two subsystems, Sales and Production, is used for analysis. The Sales subsystem includes five tables: customers, staff, orders, stores, and order_items. The Production subsystem includes four tables: categories, products, stocks, and brands.  
![relational database structure](https://www.googleapis.com/download/storage/v1/b/kaggle-user-content/o/inbox%2F4146319%2Fc5838eb006bab3938ad94de02f58c6c1%2FSQL-Server-Sample-Database.png?generation=1692609884383007&alt=media)  
– Source: [Bike Store Relational Database | SQL](https://www.kaggle.com/datasets/dillonmyrick/bike-store-sample-database)  
For convenience and clarity, I also added the order_statuses table, which links the order status ID with the status name, because a numerical label alone is not enough to understand, especially for outside users. 

## Tools and Technologies
To work with the data, I created a connection to the local PostgreSQL server via pgAdmin 4, then created a relational database using the above data, to which I connected via DBeaver, where I created, tested, and executed all queries.  
Sometimes, when importing data from CSV files into relational database tables, errors occurred due to mismatches between the data types in the file and the specified data types of the table columns. To find and fix the problem, I used the Python libraries NumPy and Pandas in the Jupyter Notebook environment installed in Visual Studio Code.  
Tableau Public was used to visualize data and create dashboards.  
List of tools and technologies:  
– PostgreSQL  
– pgAdmin 4  
– DBeaver  
– Python: NumPy, Pandas  
– Jupyter Notebook  
– Visual Studio Code  
– Tableau Public  

## Methods, Functions and Techniques
The following list represents functions, techniques, and SQL features utilized within the project.

#### Core Query Architecture
+ Modular structure based on CTEs
+ Multi-step data preparation using chained WITH blocks

#### Time & Date Processing
+ generate_series() used to build a calendar table
+ DATE_TRUNC('month', ...) for monthly aggregation
+ Interval arithmetic: year_month + interval '1 month'
+ Fixed-date filtering using DATE 'YYYY-MM-DD' literals

#### Aggregation & Metrics
+ SUM, AVG, COUNT, COUNT(DISTINCT ...)
+ Conditional aggregation with FILTER (WHERE ...)
+ Rate calculations using CASE WHEN ...
+ ROUND(...) and COALESCE(...) for result formatting and null handling
+ NULLIF(...) to avoid division-by-zero errors

#### Join Techniques
+ LEFT JOIN for optional stock and product matching
+ Self-join in time-shifted regression (month + 1 interval)
+ Multi-table joins for category / brand / store breakdowns

#### Regression & Analytics (PostgreSQL Statistical Functions)
+ Used to evaluate influence of discounts and delivery timeliness: REGR_SLOPE(y, x), REGR_INTERCEPT(y, x), REGR_R2(y, x)

## Main stages
The project implementation included the following main stages:
+ First, using PostgreSQL, I analyzed core business indicators such as average order check, total orders, revenue, and customer activity over time. This revealed a critical issue: after March 2018, despite ongoing customer activity and order creation, shipments stopped — resulting in zero revenue.
+ Next, I tested multiple hypotheses to identify the reason of the zero revenue. Among the options considered were the absence of ordered items, labor shortages, financial problems associated with opening new stores or incorrect calculations of product demand and, as a result, incorrect capital investments. I also evaluated whether timeliness of delivery affected the number of orders in the following month using regression models.
+ I further explored the key metrics that reflect overall business success: revenue by city, revenue by state/store, staff KPIs (order completion, delivery timeliness, profitability), and the impact of discount policies on sales via regression across key metrics such as average check, order count, sales volume and revenue.
+ Then, I built a Tableau dashboard to visualize key metrics, including revenue, average check, customers and orders trends, capital efficiency, revenue by city, revenue by state/store, staff performance and discount effects — with breakdowns by store, category, brand, and region.
+ Finally, I wrote detailed documentation that allows to effectively interact and maintain the dashboard.

## Results
![relational database structure](https://i.imgur.com/c05PbeM.png)  
– Link to the dashboard: [Business Performance Analysis of a chain of bicycle shops](https://public.tableau.com/views/BusinessPerformanceAnalysisofachainofbicycleshops/Dashboard1?:language=en-US&:sid=&:redirect=auth&:display_count=n&:origin=viz_share_link)  
+ The analysis revealed that revenue stopped after March 2018, despite orders continuing to be placed. Hypotheses related to lack of staff, product shortages, or operational shutdown were rejected: all employees remained active, only ~4% of ordered items were out of stock, and all stores had been operating since the beginning of the data range.
+ Delivery delays were also ruled out: the regression between delivery timeliness and monthly order count was only 1–6%. Notably, the first month with zero revenue had the highest number of orders and unique customers.
+ The most likely cause was incorrect demand forecasting and, consequently, ineffective capital allocation. Capital efficiency was below 50% for nearly all brand–category combinations, with only one case reaching 90%. As a result, initial investments failed to pay off, and the business ran out of funds.
+ Key metrics show that revenue and average check grew until April 2018, while the number of orders and unique customers stayed stable. Geographic analysis indicates that the New York store generated significantly more revenue than the + California and Texas stores.
Employee performance was good and proportionate, except for delivery timeliness (55–70%). Since workload varied greatly (from 71 to 521 orders per employee), low timeliness is likely due to issues with the delivery contractor, not staff efficiency.
+ Regression analysis of discounts showed no meaningful impact on average check, order count, sales volume, or revenue, indicating that the discount policy was ineffective. This indicates that the discount policy is ineffective in all three stores.

## Next steps
The next stage should focus on confirming whether poor capital allocation was the real cause of the shutdown by rebuilding a full financial picture. It is also worth developing a demand forecasting model to test alternative inventory strategies and evaluate how much money could have been saved.  
Since discounts did not affect sales, the pricing approach should be reconsidered, and delivery performance should be reviewed in terms of both speed and cost. Expanding the dashboard with scenario testing and automated updates will help turn the findings into practical recommendations for a future relaunch or for use in similar businesses.
