USE olist_analytics;

-- Matikan pengecekan FK sementara agar proses bulk load berjalan mulus
SET FOREIGN_KEY_CHECKS = 0;

-- 1. Customers
LOAD DATA LOCAL INFILE 'C:/Project Data Analisis Mandiri dgn SQL/Project 1 (Brazilian E-Commerce Public Dataset)/CSV Package from Kaggle/olist_customers_dataset.csv'
INTO TABLE customers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(customer_id, customer_unique_id, customer_zip_code_prefix, customer_city, customer_state);

-- 2. Sellers
LOAD DATA LOCAL INFILE 'C:/Project Data Analisis Mandiri dgn SQL/Project 1 (Brazilian E-Commerce Public Dataset)/CSV Package from Kaggle/olist_sellers_dataset.csv'
INTO TABLE sellers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(seller_id, seller_zip_code_prefix, seller_city, seller_state);

-- 3. Product Category Translation
LOAD DATA LOCAL INFILE 'C:/Project Data Analisis Mandiri dgn SQL/Project 1 (Brazilian E-Commerce Public Dataset)/CSV Package from Kaggle/product_category_name_translation.csv'
INTO TABLE product_category_name_translation
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(product_category_name, product_category_name_english);

-- 4. Products
LOAD DATA LOCAL INFILE 'C:/Project Data Analisis Mandiri dgn SQL/Project 1 (Brazilian E-Commerce Public Dataset)/CSV Package from Kaggle/olist_products_dataset.csv'
INTO TABLE products
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(product_id, @cat, @name_len, @desc_len, @photos, @weight, @length, @height, @width)
SET
    product_category_name = NULLIF(@cat, ''),
    product_name_lenght = NULLIF(@name_len, ''),
    product_description_lenght = NULLIF(@desc_len, ''),
    product_photos_qty = NULLIF(@photos, ''),
    product_weight_g = NULLIF(@weight, ''),
    product_length_cm = NULLIF(@length, ''),
    product_height_cm = NULLIF(@height, ''),
    product_width_cm = NULLIF(@width, '');

-- 5. Orders
LOAD DATA LOCAL INFILE 'C:/Project Data Analisis Mandiri dgn SQL/Project 1 (Brazilian E-Commerce Public Dataset)/CSV Package from Kaggle/olist_orders_dataset.csv'
INTO TABLE orders
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(order_id, customer_id, order_status, @purchase, @approved, @carrier, @delivered, @estimated)
SET
    order_purchase_timestamp = NULLIF(@purchase, ''),
    order_approved_at = NULLIF(@approved, ''),
    order_delivered_carrier_date = NULLIF(@carrier, ''),
    order_delivered_customer_date = NULLIF(@delivered, ''),
    order_estimated_delivery_date = NULLIF(@estimated, '');

-- 6. Order Items
LOAD DATA LOCAL INFILE 'C:/Project Data Analisis Mandiri dgn SQL/Project 1 (Brazilian E-Commerce Public Dataset)/CSV Package from Kaggle/olist_order_items_dataset.csv'
INTO TABLE order_items
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(order_id, order_item_id, product_id, seller_id, @ship_limit, price, freight_value)
SET
    shipping_limit_date = NULLIF(@ship_limit, '');

-- 7. Order Payments
LOAD DATA LOCAL INFILE 'C:/Project Data Analisis Mandiri dgn SQL/Project 1 (Brazilian E-Commerce Public Dataset)/CSV Package from Kaggle/olist_order_payments_dataset.csv'
INTO TABLE order_payments
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(order_id, payment_sequential, payment_type, payment_installments, payment_value);

-- 8. Order Reviews
LOAD DATA LOCAL INFILE 'C:/Project Data Analisis Mandiri dgn SQL/Project 1 (Brazilian E-Commerce Public Dataset)/CSV Package from Kaggle/olist_order_reviews_dataset.csv'
INTO TABLE order_reviews
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(review_id, order_id, review_score, @title, @msg, @created, @answered)
SET
    review_comment_title = NULLIF(@title, ''),
    review_comment_message = NULLIF(@msg, ''),
    review_creation_date = NULLIF(@created, ''),
    review_answer_timestamp = NULLIF(@answered, '');

-- 9. Geolocation
LOAD DATA LOCAL INFILE 'C:/Project Data Analisis Mandiri dgn SQL/Project 1 (Brazilian E-Commerce Public Dataset)/CSV Package from Kaggle/olist_geolocation_dataset.csv'
INTO TABLE geolocation
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(geolocation_zip_code_prefix, geolocation_lat, geolocation_lng, geolocation_city, geolocation_state);

-- Aktifkan kembali pengecekan FK
SET FOREIGN_KEY_CHECKS = 1;

USE olist_analytics;

SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL SELECT 'sellers', COUNT(*) FROM sellers
UNION ALL SELECT 'category_translation', COUNT(*) FROM product_category_name_translation
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'order_payments', COUNT(*) FROM order_payments
UNION ALL SELECT 'order_reviews', COUNT(*) FROM order_reviews
UNION ALL SELECT 'geolocation', COUNT(*) FROM geolocation;