# Olist Data Profiling Report

## Scope and method

Read-only profile of nine CSV files in D:\UNI\Fifth Semester\DM\Project\01_Source_Data. Python's CSV reader handles quoted commas and embedded newlines. No source CSV was changed. Counts exclude headers. Exact duplicate rows are excess identical parsed rows after the first. Duplicate-key excess rows are separate from duplicate key groups. Exact rows were compared with SHA-256 digests.

**Classification:** genuine issue = verified structural/domain violation; expected missing data = optional or lifecycle-dependent; requires investigation = the profile cannot establish whether the value is wrong.

## Inventory

| File | Rows | Columns | Bytes | Last modified UTC |
|---|---:|---:|---:|---|
| olist_customers_dataset.csv | 99441 | 5 | 9033957 | 2021-10-01 17:08:42 |
| olist_geolocation_dataset.csv | 1000163 | 5 | 61273883 | 2021-10-01 17:08:44 |
| olist_order_items_dataset.csv | 112650 | 7 | 15438671 | 2021-10-01 17:08:48 |
| olist_order_payments_dataset.csv | 103886 | 5 | 5777138 | 2021-10-01 17:08:50 |
| olist_order_reviews_dataset.csv | 99224 | 7 | 14451670 | 2021-10-01 17:08:52 |
| olist_orders_dataset.csv | 99441 | 8 | 17654914 | 2021-10-01 17:08:52 |
| olist_products_dataset.csv | 32951 | 9 | 2379446 | 2021-10-01 17:08:54 |
| olist_sellers_dataset.csv | 3095 | 4 | 174703 | 2021-10-01 17:08:56 |
| product_category_name_translation.csv | 71 | 2 | 2613 | 2021-10-01 17:08:56 |

## 1. Duplicate analysis

| File | Exact duplicate excess rows | Candidate key | Duplicate groups | Duplicate-key excess rows | Example IDs |
|---|---:|---|---:|---:|---|
| olist_customers_dataset.csv | 0 | customer_id | 0 | 0 | none |
| olist_customers_dataset.csv | 0 | customer_unique_id (grouping key, not row PK) | 2997 | 3345 | b6c083700ca8c135ba9f0f132930d4e8, a40096fc0a3862e9e12bc55b5f8e6ab2, b8b3c435a58aebd788a477bed8342910, 66980c3775537536f77b434d74e520f5, 788313d21c3507fe890921f6e17aa679 |
| olist_geolocation_dataset.csv | 261831 | geolocation_zip_code_prefix | 17972 | 981148 | 01046, -23.546081127035535, -46.64482029837157, sao paulo, SP; 01046, -23.546081127035535, -46.64482029837157, sao paulo, SP; 01046, -23.546081127035535, -46.64482029837157, sao paulo, SP; 01009, -23.54693540437998, -46.63658792659698, sao paulo, SP; 01046, -23.546081127035535, -46.64482029837157, sao paulo, SP |
| olist_geolocation_dataset.csv | 261831 | geolocation_zip_code_prefix + geolocation_lat + geolocation_lng | 131707 | 280009 | 01046/-23.546081127035535/-46.64482029837157, 01009/-23.54693540437998/-46.63658792659698, 01046/-23.54532011933758/-46.64406863434122, 01050/-23.54985418067998/-46.643139396906825, 01032/-23.540774688874112/-46.63551484303775 |
| olist_order_items_dataset.csv | 0 | order_id + order_item_id | 0 | 0 | none |
| olist_order_payments_dataset.csv | 0 | order_id + payment_sequential | 0 | 0 | none |
| olist_order_reviews_dataset.csv | 0 | review_id | 789 | 814 | 3242cc306a9218d0377831e175d62fbf/9c5bfba7de6a4abbb6ba0baab78d1622, 308316408775d1600dad81bd3184556d/3fe4dbcdb046a475dbf25463c1ca78bd, 8ee90ac383cf825bb7f4756130d4e74a/75d5d3d16567a27eefc5752aeb063072, d433c252647c51309432ca0b763f969b/191abde9c3bf77d1ce67d100d8db6d15, 03a6a25db577d0689440933055111897/3fde8b7313af6b37b84b5c7594d7add0 |
| olist_order_reviews_dataset.csv | 0 | review_id + order_id | 0 | 0 | none |
| olist_order_reviews_dataset.csv | 0 | order_id (review grain check) | 547 | 551 | 5040757d4e06a4be96d3827b860b4e7c, cf73e2cb1f4a9480ed70c154da3d954a, e1bc1083cd7acd30d0576335373b907d, c7cfea0c153e6382e32e84c2a9dd7d2e, f9c78e6e58306dc81efbbada1ac11f24 |
| olist_orders_dataset.csv | 0 | order_id | 0 | 0 | none |
| olist_products_dataset.csv | 0 | product_id | 0 | 0 | none |
| olist_sellers_dataset.csv | 0 | seller_id | 0 | 0 | none |
| product_category_name_translation.csv | 0 | product_category_name | 0 | 0 | none |
Geolocation has no declared row ID; ZIP prefix is tested as a nonunique candidate. customer_unique_id is a grouping identity and is not unique (3,345 excess rows across 2,997 repeated values). The geolocation ZIP+latitude+longitude composite and review order_id are also nonunique; use the checked review_id + order_id pair for review rows. Item and payment sequence values are per order; the tested composites are order_id + order_item_id and order_id + payment_sequential. Review grain is checked with review_id and review_id + order_id.

## 2. Referential integrity

| Relationship | Unmatched rows | Example child/key | Result |
|---|---:|---|---|
| orders.customer_id -> customers.customer_id | 0 | none | all matched |
| items.order_id -> orders.order_id | 0 | none | all matched |
| items.product_id -> products.product_id | 0 | none | all matched |
| items.seller_id -> sellers.seller_id | 0 | none | all matched |
| payments.order_id -> orders.order_id | 0 | none | all matched |
| reviews.order_id -> orders.order_id | 0 | none | all matched |
| translation category -> products category | 0 | none | all matched |

| Category coverage | Count | Example values | Assessment |
|---|---:|---|---|
| Product categories without translation | 2 distinct categories; 13 product rows | pc_gamer, portateis_cozinha_e_preparadores_de_alimentos | Requires investigation; decide whether to retain untranslated Portuguese names or add a validated mapping |
| Products with blank category | 610 | none | Missing source value; preserve as unknown |
| Translation categories missing from products | 0 | none | Requires investigation |

## 3. Data consistency

### Order status and missing timestamps

Counts are exact; examples are order IDs with the field missing.

| Status | Timestamp column | Missing rows | Example order IDs |
|---|---|---:|---|
| approved | order_delivered_carrier_date | 2 | a2e4c44360b4a57bdff22f3a4630c173, 132f1e724165a07f6362532bfb97486e |
| approved | order_delivered_customer_date | 2 | a2e4c44360b4a57bdff22f3a4630c173, 132f1e724165a07f6362532bfb97486e |
| canceled | order_approved_at | 141 | 00b1cb0320190ca0daa2c88b35206009, ed3efbd3a87bea76c2812c66a0b32219, df8282afe61008dc26c6c31011474d02 |
| canceled | order_delivered_carrier_date | 550 | 1b9ecfe83cdc259250e1a8aca174f0ad, 00b1cb0320190ca0daa2c88b35206009, ed3efbd3a87bea76c2812c66a0b32219 |
| canceled | order_delivered_customer_date | 619 | 1b9ecfe83cdc259250e1a8aca174f0ad, 714fb133a6730ab81fa1d3c1b2007291, 3a129877493c8189c59c60eb71d97c29 |
| created | order_approved_at | 5 | b5359909123fa03c50bdb0cfed07f098, dba5062fbda3af4fb6c33b1e040ca38f, 7a4df5d8cff4090e541401a20a22bb80 |
| created | order_delivered_carrier_date | 5 | b5359909123fa03c50bdb0cfed07f098, dba5062fbda3af4fb6c33b1e040ca38f, 7a4df5d8cff4090e541401a20a22bb80 |
| created | order_delivered_customer_date | 5 | b5359909123fa03c50bdb0cfed07f098, dba5062fbda3af4fb6c33b1e040ca38f, 7a4df5d8cff4090e541401a20a22bb80 |
| delivered | order_approved_at | 14 | e04abd8149ef81b95221e88f6ed9ab6a, 8a9adc69528e1001fc68dd0aaebbb54a, 7013bcfc1c97fe719a7b5e05e61c12db |
| delivered | order_delivered_carrier_date | 2 | 2aa91108853cecb43c84a5dc5b277475, 2d858f451373b04fb5c984a1cc2defaf |
| delivered | order_delivered_customer_date | 8 | 2d1e2d5bf4dc7227b3bfebb81328c15f, f5dd62b788049ad9fc0526e3ad11a097, 2ebdfc4f15f23b91474edf87475f108e |
| invoiced | order_delivered_carrier_date | 314 | 136cce7faa42fdb2cefd53fdc79a6098, 0760a852e4e9d89eb77bf631eaaf1c84, 38b7efdf33dd5561f4f5d4f6e07b0414 |
| invoiced | order_delivered_customer_date | 314 | 136cce7faa42fdb2cefd53fdc79a6098, 0760a852e4e9d89eb77bf631eaaf1c84, 38b7efdf33dd5561f4f5d4f6e07b0414 |
| processing | order_delivered_carrier_date | 301 | 15bed8e2fec7fdbadb186b57c46c92f2, d3c8851a6651eeff2f73b0e011ac45d0, 6a6c7d523fd59eb5bbefc007331af717 |
| processing | order_delivered_customer_date | 301 | 15bed8e2fec7fdbadb186b57c46c92f2, d3c8851a6651eeff2f73b0e011ac45d0, 6a6c7d523fd59eb5bbefc007331af717 |
| shipped | order_delivered_customer_date | 1107 | ee64d42b8cf066f35eac1cf57de1aa85, 6942b8da583c2f9957e990d028607019, 36530871a5e80138db53bcfd8a104d90 |
| unavailable | order_delivered_carrier_date | 609 | 8e24261a7e58791d10cb1bf9da94df5c, c272bcd21c287498b4883c7512019702, 37553832a3a89c9b2db59701c357ca67 |
| unavailable | order_delivered_customer_date | 609 | 8e24261a7e58791d10cb1bf9da94df5c, c272bcd21c287498b4883c7512019702, 37553832a3a89c9b2db59701c357ca67 |


Missing operational timestamps are not automatically classified as errors: canceled/unavailable orders and orders in progress may not reach later lifecycle events.

### Date sequence checks

| Check | Violations | Example order IDs | Handling |
|---|---:|---|---|
| purchase after approval | 0 | none | No violations |
| approval after carrier handoff | 1359 | dcb36b511fcac050b97cd5c05de84dc3, 688052146432ef8253587b930b01a06d, 58d4c4747ee059eeeb865b349b41f53a, 412fccb2b44a99b36714bca3fef8ad7b, 56a4ac10a4a8f2ba7693523bb439eede | Investigate timestamp semantics/timezone |
| carrier handoff after delivery | 23 | a1abeb653a4d4cd1e142ccb8c82cd069, 383aa8b2724fe452d9ccd9934a8c628b, cb1134f9010d242e9515ad1c78ec0c39, dceb62e8fa94b46006c9554fed743df0, 5f9d46795c3126674e52becb3a1a517f | Investigate timestamp semantics/timezone |
| delivery after estimate | 7827 | 203096f03d82e0dffbc41ebc2e2bcfb7, fbf9ac61453ac646ce8ad9783d7d0af6, 8563039e855156e48fccee4d611a3196, 6ea2f835b4556291ffdc53fa0b3b95e8, 66e4624ae69e7dc89bd50222b59f581f | Investigate timestamp semantics/timezone |
| purchase after estimate | 0 | none | No violations |

### Numeric and domain checks

| File / column | Condition | Count | Example IDs and values | Assessment / handling |
|---|---|---:|---|---|
| olist_order_items_dataset.csv / freight_value | zero | 383 | 00404fa7a687c8c44ca69d42695aae73/1=0.00, 00a870c6c06346e85335524935c600c0/1=0.00, 011c899816ea29773525bd3322dbb6aa/1=0.00, 012b3f6ab7776a8ab3443a4ad7bef2e6/1=0.00, 012b3f6ab7776a8ab3443a4ad7bef2e6/2=0.00 | Zero can be valid; check business meaning |
| olist_order_payments_dataset.csv / payment_value | zero | 9 | 8bcbe01d44d147f901cd3192671144db/4=0.00, fa65dad1b0e818e3ccc5cb0e39231352/14=0.00, 6ccb433e00daae1283ccc956189c82ae/4=0.00, 4637ca194b6387e2d538dc89b124b0ee/1=0.00, 00b1cb0320190ca0daa2c88b35206009/1=0.00 | Zero can be valid; check business meaning |
| olist_products_dataset.csv / product_height_cm | above IQR upper fence | 1892 | ef4f89f8ee26b84496a7f8e7dc76029d=105.0, e940125d0a3c309f58f41cd21e39af06=105.0, e4e9fa024c5f014419b395452a41987c=105.0, e42ad1ff7ad0843110435858ec10a2c6=105.0, d5365b4fc46af0e0679ce35e818b4b0a=105.0 | Statistical outlier; inspect, not a validity rule |
| olist_products_dataset.csv / product_length_cm | above IQR upper fence | 1380 | fa2d929efb6b3c378099488dd6b02ca5=105.0, f7a5131ee6e422257630fe35c9b7875a=105.0, f79e80cef766188c58d8231218a2ae3d=105.0, f6f66f6bb78ecbb86093da5be2f40304=105.0, f38ce47371f868581f8c2df4ffa47fb6=105.0 | Statistical outlier; inspect, not a validity rule |
| olist_products_dataset.csv / product_weight_g | above IQR upper fence | 4551 | 26644690fde745fc4654719c3904e1db=40425.0, ffa4ff381e25872b5bf85353ff7ab0c9=30000.0, fe5915b903037937488e868f2dde0ff3=30000.0, f97ad9066c718a6cef93dfcf253d3e0d=30000.0, f6a84928571f68635beb0f5c9333c6f3=30000.0 | Statistical outlier; inspect, not a validity rule |
| olist_products_dataset.csv / product_weight_g | nonpositive | 4 | 36ba42dd187055e1fbe943b2d11430ca=0.0, 8038040ee2a71048d4bdbbdc985b69ab=0.0, 81781c0fed9fe1ad6e8c81fca1e1cb08=0.0, e673e90efa65a5409ff4196c038bb5af=0.0 | Potential issue; verify rules and preserve original |
| olist_products_dataset.csv / product_width_cm | above IQR upper fence | 912 | b17808303e15dd50538c011b44295427=118.0, cb428376d66b5e216d2ef9f3b27fc172=105.0, a2f4e28e50f60566eeb99f842ffc0fd9=105.0, 6d30e5e702df2b8719d9c6be1bdf425b=105.0, 3b17f6528c9e2a01b2f75f844a60ddae=105.0 | Statistical outlier; inspect, not a validity rule |
| olist_order_payments_dataset.csv / payment_installments | nonpositive/noninteger | 2 | 744bade1fcf9ff3f31d860ace076d422/2=0, 1a57108394169c0b47d8f876acc9ba2d/2=0 | Validate source before conversion; preserve original |

No quantity column exists in these nine schemas. order_item_id is a per-order sequence/line identifier, not quantity; confirm source grain before deriving quantity.

### Checks with zero findings

| File / column | Rule | Count | Examples |
|---|---|---:|---|
| order_items.price | negative | 0 | none |
| order_items.price | zero | 0 | none |
| order_items.freight_value | negative | 0 | none |
| order_payments.payment_value | negative | 0 | none |
| payment_installments | negative | 0 | none |
| payment_sequential | nonpositive | 0 | none |
| order_item_id (sequence, not quantity) | nonpositive | 0 | none |
| review_score outside integer 1-5 | invalid | 0 | none |
| product_length_cm | nonpositive | 0 | none |
| product_height_cm | nonpositive | 0 | none |
| product_width_cm | nonpositive | 0 | none |

Negative monetary values were checked for both item price/freight and payment value. This table lists tested rules with zero findings; nonzero zero-value, nonpositive, and outlier counts appear in the preceding numeric findings table.

### Product measure distribution

| Column | Min | Median | Max | Upper IQR fence | Above fence |
|---|---:|---:|---:|---:|---:|
| product_weight_g | 0.0 | 700.0 | 40425.0 | 4300.000 | 4551 |
| product_length_cm | 7.0 | 25.0 | 105.0 | 68.000 | 1380 |
| product_height_cm | 2.0 | 13.0 | 105.0 | 40.500 | 1892 |
| product_width_cm | 6.0 | 20.0 | 118.0 | 52.500 | 912 |

IQR fences are screening heuristics, not physical limits. Outliers require review; they are not automatically errors.

### Important blanks

| File / column | Blank rows | Example record IDs | Classification and handling |
|---|---:|---|---|
| olist_order_reviews_dataset.csv / review_comment_message | 58274 | 7bc2406110b926393aa56f80a40eba40/73fc7af87114b39712e6da79b0a377eb, 80e641a11e56f04c1ad469d5645fdfde/a548910a1c6147796b98fdf73dbeba33, 228ce5500dc1d8e020d8d1322874b6f0/f9e4b658b201a9f2ecdecbb34bed034b | Expected optional review text; preserve as blank/null. |
| olist_order_reviews_dataset.csv / review_comment_title | 87658 | 7bc2406110b926393aa56f80a40eba40/73fc7af87114b39712e6da79b0a377eb, 80e641a11e56f04c1ad469d5645fdfde/a548910a1c6147796b98fdf73dbeba33, 228ce5500dc1d8e020d8d1322874b6f0/f9e4b658b201a9f2ecdecbb34bed034b | Expected optional review text; preserve as blank/null. |
| olist_products_dataset.csv / product_category_name | 610 | a41e356c76fab66334f36de622ecbd3a, d8dee61c2034d6d075997acef1870e9b, 56139431d72cd51f19eb9f7dae4d1617 | Requires investigation; preserve missing value and assess impact on analyses. |
| olist_products_dataset.csv / product_description_lenght | 610 | a41e356c76fab66334f36de622ecbd3a, d8dee61c2034d6d075997acef1870e9b, 56139431d72cd51f19eb9f7dae4d1617 | Requires investigation; preserve missing value and assess impact on analyses. |
| olist_products_dataset.csv / product_height_cm | 2 | 09ff539a621711667c43eba6a3bd8466, 5eb564652db742ff8f28759cd8d2652a | Requires investigation; preserve missing value and assess impact on analyses. |
| olist_products_dataset.csv / product_length_cm | 2 | 09ff539a621711667c43eba6a3bd8466, 5eb564652db742ff8f28759cd8d2652a | Requires investigation; preserve missing value and assess impact on analyses. |
| olist_products_dataset.csv / product_name_lenght | 610 | a41e356c76fab66334f36de622ecbd3a, d8dee61c2034d6d075997acef1870e9b, 56139431d72cd51f19eb9f7dae4d1617 | Requires investigation; preserve missing value and assess impact on analyses. |
| olist_products_dataset.csv / product_photos_qty | 610 | a41e356c76fab66334f36de622ecbd3a, d8dee61c2034d6d075997acef1870e9b, 56139431d72cd51f19eb9f7dae4d1617 | Requires investigation; preserve missing value and assess impact on analyses. |
| olist_products_dataset.csv / product_weight_g | 2 | 09ff539a621711667c43eba6a3bd8466, 5eb564652db742ff8f28759cd8d2652a | Requires investigation; preserve missing value and assess impact on analyses. |
| olist_products_dataset.csv / product_width_cm | 2 | 09ff539a621711667c43eba6a3bd8466, 5eb564652db742ff8f28759cd8d2652a | Requires investigation; preserve missing value and assess impact on analyses. |

## 4. Value distributions

### Order status

| order_status | Count |
|---|---:|
| delivered | 96478 |
| shipped | 1107 |
| canceled | 625 |
| unavailable | 609 |
| invoiced | 314 |
| processing | 301 |
| created | 5 |
| approved | 2 |

### Payment type

| payment_type | Count |
|---|---:|
| credit_card | 76795 |
| boleto | 19784 |
| voucher | 5775 |
| debit_card | 1529 |
| not_defined | 3 |

### Review score

| review_score | Count |
|---|---:|
| 1 | 11424 |
| 2 | 3151 |
| 3 | 8179 |
| 4 | 19142 |
| 5 | 57328 |

### Top 15 product categories

| product_category_name | Product rows |
|---|---:|
| cama_mesa_banho | 3029 |
| esporte_lazer | 2867 |
| moveis_decoracao | 2657 |
| beleza_saude | 2444 |
| utilidades_domesticas | 2335 |
| automotivo | 1900 |
| informatica_acessorios | 1639 |
| brinquedos | 1411 |
| relogios_presentes | 1329 |
| telefonia | 1134 |
| bebes | 919 |
| perfumaria | 868 |
| papelaria | 849 |
| fashion_bolsas_e_acessorios | 849 |
| cool_stuff | 789 |

## 5. Finding register

| File | Column/key | Count | Example IDs/values | Classification | Recommended handling |
|---|---|---:|---|---|---|
| olist_geolocation_dataset.csv | all columns (exact row) | 261831 | 01046, -23.546081127035535, -46.64482029837157, sao paulo, SP; 01046, -23.546081127035535, -46.64482029837157, sao paulo, SP; 01046, -23.546081127035535, -46.64482029837157, sao paulo, SP; 01009, -23.54693540437998, -46.63658792659698, sao paulo, SP; 01046, -23.546081127035535, -46.64482029837157, sao paulo, SP | Requires investigation | Confirm row grain before deduplication. |
| olist_geolocation_dataset.csv | geolocation_zip_code_prefix | 981148 | 01046/sao paulo, 01013/sao paulo, 01012/sao paulo, 01037/são paulo, 01011/são paulo | Requires investigation | ZIP prefix is not a unique row key; aggregate or use full coordinates according to analysis needs. |
| olist_order_reviews_dataset.csv | review_id | 814 | 3242cc306a9218d0377831e175d62fbf/9c5bfba7de6a4abbb6ba0baab78d1622, 308316408775d1600dad81bd3184556d/3fe4dbcdb046a475dbf25463c1ca78bd, 8ee90ac383cf825bb7f4756130d4e74a/75d5d3d16567a27eefc5752aeb063072, d433c252647c51309432ca0b763f969b/191abde9c3bf77d1ce67d100d8db6d15, 03a6a25db577d0689440933055111897/3fde8b7313af6b37b84b5c7594d7add0 | Requires investigation | Confirm the source review grain; review_id + order_id is unique in these files. |
| olist_products_dataset.csv | product_category_name (no translation; 2 distinct categories) | 13 product rows | 0105b5323d24fc655f73052694dbbb3a (pc_gamer), 6fd83eb3e0799b775e4f946bd66657c0 (portateis_cozinha_e_preparadores_de_alimentos), 5d923ead886c44b86845f69e50520c3e (portateis_cozinha_e_preparadores_de_alimentos), 6727051471a0fc4a0e7737b57bff2549 (pc_gamer), bed164d9d628cf0593003389c535c6e0 (portateis_cozinha_e_preparadores_de_alimentos) | Requires investigation | Preserve source category; add mappings only from a validated translation source. |

| olist_orders_dataset.csv | order_approved_at (missing) | 160 | 00b1cb0320190ca0daa2c88b35206009, ed3efbd3a87bea76c2812c66a0b32219, df8282afe61008dc26c6c31011474d02, 8d4c637f1accf7a88a4555f02741e606, 7a9d4c7f9b068337875b95465330f2fc | Expected/status-dependent missing data | Review against order_status; retain as null unless rules justify imputation. |
| olist_orders_dataset.csv | order_delivered_carrier_date (missing) | 1783 | 136cce7faa42fdb2cefd53fdc79a6098, 0760a852e4e9d89eb77bf631eaaf1c84, 15bed8e2fec7fdbadb186b57c46c92f2, 8e24261a7e58791d10cb1bf9da94df5c, d3c8851a6651eeff2f73b0e011ac45d0 | Expected/status-dependent missing data | Review against order_status; retain as null unless rules justify imputation. |
| olist_orders_dataset.csv | order_delivered_customer_date (missing) | 2965 | 136cce7faa42fdb2cefd53fdc79a6098, ee64d42b8cf066f35eac1cf57de1aa85, 0760a852e4e9d89eb77bf631eaaf1c84, 15bed8e2fec7fdbadb186b57c46c92f2, 6942b8da583c2f9957e990d028607019 | Expected/status-dependent missing data | Review against order_status; retain as null unless rules justify imputation. |
| olist_orders_dataset.csv | timestamp sequence: approval after carrier handoff | 1359 | dcb36b511fcac050b97cd5c05de84dc3, 688052146432ef8253587b930b01a06d, 58d4c4747ee059eeeb865b349b41f53a, 412fccb2b44a99b36714bca3fef8ad7b, 56a4ac10a4a8f2ba7693523bb439eede | Requires investigation | Verify lifecycle and timezone semantics; do not alter source timestamps. |
| olist_orders_dataset.csv | timestamp sequence: carrier handoff after delivery | 23 | a1abeb653a4d4cd1e142ccb8c82cd069, 383aa8b2724fe452d9ccd9934a8c628b, cb1134f9010d242e9515ad1c78ec0c39, dceb62e8fa94b46006c9554fed743df0, 5f9d46795c3126674e52becb3a1a517f | Requires investigation | Verify lifecycle and timezone semantics; do not alter source timestamps. |
| olist_orders_dataset.csv | timestamp sequence: delivery after estimate | 7827 | 203096f03d82e0dffbc41ebc2e2bcfb7, fbf9ac61453ac646ce8ad9783d7d0af6, 8563039e855156e48fccee4d611a3196, 6ea2f835b4556291ffdc53fa0b3b95e8, 66e4624ae69e7dc89bd50222b59f581f | Requires investigation | Verify lifecycle and timezone semantics; do not alter source timestamps. |

## Summary and next steps for Person 1

1. Use order_id for orders; validate the item/payment composite keys above. Confirm review grain before joining reviews.
2. Preserve source rows. Investigate nonzero duplicate, unmatched-reference, domain, and timestamp findings; do not deduplicate or impute without a documented rule.
3. Interpret missing order timestamps by status. Review comments are optional. Assess product blanks and IQR outliers before category or shipping-size analyses.
4. Confirm the order-item row grain before deriving quantity; no quantity field is supplied.
5. Aggregate geolocation by postal prefix before joining because prefixes repeat.

## Verification notes

Counts and examples are from the nine files present at the specified path. Candidate keys are based on inspected schema; ambiguous cases are labeled for investigation. The source CSVs were not modified.
