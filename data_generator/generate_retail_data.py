"""
Script: generate_retail_data.py
Project: Nusantara Retail Data Pipeline
Author: Dimas Bratakusumah, S.Kom
Description:
    Generates realistic, multi-source dirty transactional & master data
    simulating an Indonesian modern FMCG retail enterprise (PT Nusantara Retail Sentosa).
    
    Source Systems:
    1. POS (Point of Sales - In-store Cashier):
       - pos_stores.csv
       - pos_transactions.csv
       - pos_transaction_items.csv
    2. CRM (Customer Relationship Management & Merchandising):
       - crm_customers.csv
       - crm_customer_addresses.csv (Includes multi-address moves for SCD Type 2 testing)
       - crm_products.csv
       - crm_loyalty_tiers.csv

    Injected Real-World Dirty Data Anomalies:
    - ANO-01: Duplicate transaction records (cashier network retry sync).
    - ANO-02: Mixed date formats (YYYY-MM-DD, DD/MM/YYYY, and malformed strings).
    - ANO-03: Malformed NIK (non-16 digits, hyphens) and dirty phone numbers (+62, 08, 62).
    - ANO-04: Non-positive quantities (<= 0) and zero/negative prices.
    - ANO-05: Orphan item SKUs (purchased products not found in CRM master catalog).
    - ANO-06: Customer address migration over time (SCD Type 2 lifecycle tracking).
"""

import os
import random
from datetime import datetime, timedelta
import pandas as pd
from faker import Faker

# Fix seed for deterministic reproducibility
SEED = 42
random.seed(SEED)
fake = Faker("id_ID")
fake.seed_instance(SEED)

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_DIR = os.path.join(BASE_DIR, "01_datasets")
POS_DIR = os.path.join(DATA_DIR, "source_pos")
CRM_DIR = os.path.join(DATA_DIR, "source_crm")

os.makedirs(POS_DIR, exist_ok=True)
os.makedirs(CRM_DIR, exist_ok=True)

print("=" * 70)
print("  NUSANTARA RETAIL DATA PIPELINE - ENTERPRISE DATA GENERATOR")
print("=" * 70)

# ----------------------------------------------------------------------
# 1. POS STORES MASTER (pos_stores.csv)
# ----------------------------------------------------------------------
print("\n[1/7] Generating POS Stores Master Data...")

stores_data = [
    ("STR-JKT-001", "Nusantara Mart Grand Indonesia", "Hypermarket", "Jakarta Pusat", "DKI Jakarta", "Jabodetabek", "2020-01-15"),
    ("STR-JKT-002", "Nusantara Mart Kelapa Gading", "Hypermarket", "Jakarta Utara", "DKI Jakarta", "Jabodetabek", "2020-03-10"),
    ("STR-JKT-003", "Nusantara Express Tebet", "Express", "Jakarta Selatan", "DKI Jakarta", "Jabodetabek", "2021-06-01"),
    ("STR-BKS-001", "Nusantara Mart Summarecon Bekasi", "Supermarket", "Bekasi", "Jawa Barat", "Jabodetabek", "2021-08-15"),
    ("STR-TGR-001", "Nusantara Mart BSD City", "Hypermarket", "Tangerang Selatan", "Banten", "Jabodetabek", "2020-11-20"),
    ("STR-BDG-001", "Nusantara Mart Dago", "Supermarket", "Bandung", "Jawa Barat", "Jawa Barat", "2020-05-12"),
    ("STR-BDG-002", "Nusantara Express Buah Batu", "Express", "Bandung", "Jawa Barat", "Jawa Barat", "2021-09-01"),
    ("STR-BDG-003", "Nusantara Mart Festival Citylink", "Hypermarket", "Bandung", "Jawa Barat", "Jawa Barat", "2022-02-14"),
    ("STR-CRB-001", "Nusantara Mart Cirebon Superblock", "Supermarket", "Cirebon", "Jawa Barat", "Jawa Barat", "2022-07-10"),
    ("STR-SMG-001", "Nusantara Mart Simpang Lima", "Supermarket", "Semarang", "Jawa Tengah", "Jawa Tengah", "2021-01-20"),
    ("STR-SLO-001", "Nusantara Mart Solo Paragon", "Supermarket", "Surakarta", "Jawa Tengah", "Jawa Tengah", "2021-04-18"),
    ("STR-YOG-001", "Nusantara Mart Malioboro", "Supermarket", "Yogyakarta", "DI Yogyakarta", "Jawa Tengah", "2020-08-10"),
    ("STR-SBY-001", "Nusantara Mart Tunjungan Plaza", "Hypermarket", "Surabaya", "Jawa Timur", "Jawa Timur", "2020-02-25"),
    ("STR-SBY-002", "Nusantara Express Rungkut", "Express", "Surabaya", "Jawa Timur", "Jawa Timur", "2021-10-05"),
    ("STR-MLG-001", "Nusantara Mart Ijen Malang", "Supermarket", "Malang", "Jawa Timur", "Jawa Timur", "2021-12-01"),
    ("STR-DPS-001", "Nusantara Mart Sunset Road Kuta", "Supermarket", "Denpasar", "Bali", "Luar Jawa", "2022-03-15"),
    ("STR-MDN-001", "Nusantara Mart Sun Plaza Medan", "Hypermarket", "Medan", "Sumatera Utara", "Luar Jawa", "2020-09-18"),
    ("STR-PLM-001", "Nusantara Mart Palembang Icon", "Supermarket", "Palembang", "Sumatera Selatan", "Luar Jawa", "2021-05-22"),
    ("STR-MKS-001", "Nusantara Mart Panakkukang Makassar", "Hypermarket", "Makassar", "Sulawesi Selatan", "Luar Jawa", "2021-07-30"),
    ("STR-BPN-001", "Nusantara Mart Balikpapan Superblock", "Supermarket", "Balikpapan", "Kalimantan Timur", "Luar Jawa", "2022-08-08")
]

df_stores = pd.DataFrame(stores_data, columns=[
    "store_id", "store_name", "store_format", "city", "province", "region", "opened_date"
])
pos_stores_path = os.path.join(POS_DIR, "pos_stores.csv")
df_stores.to_csv(pos_stores_path, index=False)
print(f"  -> Generated {len(df_stores)} stores: {pos_stores_path}")

# ----------------------------------------------------------------------
# 2. CRM PRODUCTS MASTER (crm_products.csv)
# ----------------------------------------------------------------------
print("\n[2/7] Generating CRM Master Products Catalog...")

products_catalog = [
    # Makanan & Minuman
    ("SKU-FMCG-001", "Indomie Mi Goreng Spesial 85g", "Makanan & Minuman", "Mi Instan", 2800, 3500),
    ("SKU-FMCG-002", "Indomie Kuah Ayam Bawang 69g", "Makanan & Minuman", "Mi Instan", 2700, 3300),
    ("SKU-FMCG-003", "Mie Sedaap Goreng Original 90g", "Makanan & Minuman", "Mi Instan", 2750, 3400),
    ("SKU-FMCG-004", "Aqua Air Mineral Botol 600ml", "Makanan & Minuman", "Air Mineral", 2500, 4000),
    ("SKU-FMCG-005", "Le Minerale Air Mineral 600ml", "Makanan & Minuman", "Air Mineral", 2400, 3800),
    ("SKU-FMCG-006", "Teh Botol Sosro Kotak 250ml", "Makanan & Minuman", "Minuman Ringan", 3000, 4500),
    ("SKU-FMCG-007", "Ultra Milk Susu UHT Cokelat 1000ml", "Makanan & Minuman", "Susu & Olahan", 16500, 21500),
    ("SKU-FMCG-008", "Bear Brand Susu Steril 189ml", "Makanan & Minuman", "Susu & Olahan", 8800, 11500),
    ("SKU-FMCG-009", "Kopi Kapal Api Spesial Mix 10x24g", "Makanan & Minuman", "Kopi & Teh", 11500, 15000),
    ("SKU-FMCG-010", "Good Day Cappuccino 10x25g", "Makanan & Minuman", "Kopi & Teh", 14000, 18500),
    
    # Kebutuhan Dapur & Bahan Pokok
    ("SKU-FMCG-011", "Bimoli Minyak Goreng Pouch 2L", "Kebutuhan Dapur", "Minyak Goreng", 31000, 38500),
    ("SKU-FMCG-012", "Filma Minyak Goreng Pouch 2L", "Kebutuhan Dapur", "Minyak Goreng", 32000, 39500),
    ("SKU-FMCG-013", "Gulaku Gula Pasir Tebu Kuning 1kg", "Kebutuhan Dapur", "Gula & Pemanis", 14500, 18000),
    ("SKU-FMCG-014", "Segitiga Biru Tepung Terigu 1kg", "Kebutuhan Dapur", "Tepung", 10500, 13500),
    ("SKU-FMCG-015", "Bango Kecap Manis Refill 520ml", "Kebutuhan Dapur", "Saus & Kecap", 21000, 26500),
    ("SKU-FMCG-016", "ABC Sambal Asli Botol 275ml", "Kebutuhan Dapur", "Saus & Kecap", 12500, 16000),
    ("SKU-FMCG-017", "Royco Kaldu Ayam Bumbu Masak 230g", "Kebutuhan Dapur", "Bumbu Penyedap", 9500, 12500),
    ("SKU-FMCG-018", "Beras Ramos Premium Topi Koki 5kg", "Kebutuhan Dapur", "Beras", 64000, 77000),
    ("SKU-FMCG-019", "Sedaap Minyak Goreng Pouch 2L", "Kebutuhan Dapur", "Minyak Goreng", 30500, 37500),
    ("SKU-FMCG-020", "Blue Band Serbaguna Margarin 200g", "Kebutuhan Dapur", "Bahan Roti & Kue", 8000, 11000),
    
    # Perawatan Diri (Personal Care)
    ("SKU-FMCG-021", "Lifebuoy Sabun Cair Total 10 450ml", "Perawatan Diri", "Sabun & Sampo", 21000, 27500),
    ("SKU-FMCG-022", "Dettol Sabun Cair Original 410ml", "Perawatan Diri", "Sabun & Sampo", 28000, 36000),
    ("SKU-FMCG-023", "Pantene Shampoo Hair Fall Control 290ml", "Perawatan Diri", "Sabun & Sampo", 38000, 49000),
    ("SKU-FMCG-024", "Pepsodent Pasta Gigi Pencegah Gigi Berlubang 190g", "Perawatan Diri", "Perawatan Mulut", 11500, 15500),
    ("SKU-FMCG-025", "Close Up Pasta Gigi Ever Fresh 160g", "Perawatan Diri", "Perawatan Mulut", 15000, 19500),
    ("SKU-FMCG-026", "Rexona Deodorant Roll On Men Ice Cool 50ml", "Perawatan Diri", "Deodoran", 17500, 23000),
    ("SKU-FMCG-027", "Nivea Extra White Body Lotion 200ml", "Perawatan Diri", "Perawatan Tubuh", 26000, 34000),
    ("SKU-FMCG-028", "Garnier Bright Complete Facial Wash 100ml", "Perawatan Diri", "Perawatan Wajah", 24000, 31500),
    
    # Kebutuhan Rumah Tangga (Home Care)
    ("SKU-FMCG-029", "Sunlight Sabun Cuci Piring Jeruk Nipis 750ml", "Pembersih Rumah", "Pencuci Piring", 14500, 18500),
    ("SKU-FMCG-030", "Mama Lemon Jeruk Nipis Refill 780ml", "Pembersih Rumah", "Pencuci Piring", 13000, 16800),
    ("SKU-FMCG-031", "Rinso Anti Noda Deterjen Bubuk 770g", "Pembersih Rumah", "Deterjen", 18500, 24000),
    ("SKU-FMCG-032", "Attack Plus Softener Deterjen Konsentrat 800g", "Pembersih Rumah", "Deterjen", 22000, 28500),
    ("SKU-FMCG-033", "Molto Pelembut Pakaian Pure Refill 720ml", "Pembersih Rumah", "Pewangi Pakaian", 16000, 21000),
    ("SKU-FMCG-034", "Wipol Karbol Pembersih Lantai Cemara 780ml", "Pembersih Rumah", "Pembersih Lantai", 15500, 20500),
    ("SKU-FMCG-035", "Baygon Semprotan Anti Nyamuk Citrus 600ml", "Pembersih Rumah", "Insektisida", 34000, 43500)
]

df_products = pd.DataFrame(products_catalog, columns=[
    "product_sku", "product_name", "category_name", "subcategory_name", "unit_cost", "unit_price"
])
crm_products_path = os.path.join(CRM_DIR, "crm_products.csv")
df_products.to_csv(crm_products_path, index=False)
print(f"  -> Generated {len(df_products)} master products: {crm_products_path}")

# ----------------------------------------------------------------------
# 3. CRM LOYALTY TIERS (crm_loyalty_tiers.csv)
# ----------------------------------------------------------------------
print("\n[3/7] Generating CRM Loyalty Tiers...")

loyalty_tiers = [
    ("TIER-BRZ", "Bronze Member", 0, 1.00),
    ("TIER-SLV", "Silver Member", 3000000, 1.25),
    ("TIER-GLD", "Gold Member", 10000000, 1.50),
    ("TIER-PLT", "Platinum Member", 25000000, 2.00)
]

df_tiers = pd.DataFrame(loyalty_tiers, columns=[
    "tier_id", "tier_name", "min_annual_spend_idr", "point_multiplier"
])
crm_tiers_path = os.path.join(CRM_DIR, "crm_loyalty_tiers.csv")
df_tiers.to_csv(crm_tiers_path, index=False)
print(f"  -> Generated {len(df_tiers)} loyalty tiers: {crm_tiers_path}")

# ----------------------------------------------------------------------
# 4. CRM CUSTOMERS (crm_customers.csv)
# ----------------------------------------------------------------------
print("\n[4/7] Generating CRM Customers Master (with Injected Dirty NIK & Phones)...")

NUM_CUSTOMERS = 1500
customers = []
customer_ids = [f"CUST-ID-{i:05d}" for i in range(1, NUM_CUSTOMERS + 1)]

provinces_cities = {
    "DKI Jakarta": ["Jakarta Pusat", "Jakarta Selatan", "Jakarta Barat", "Jakarta Utara", "Jakarta Timur"],
    "Jawa Barat": ["Bandung", "Bekasi", "Bogor", "Depok", "Cirebon", "Cimahi"],
    "Banten": ["Tangerang", "Tangerang Selatan", "Serang"],
    "Jawa Tengah": ["Semarang", "Surakarta", "Magelang", "Tegal"],
    "DI Yogyakarta": ["Yogyakarta", "Sleman", "Bantul"],
    "Jawa Timur": ["Surabaya", "Malang", "Sidoarjo", "Gresik"],
    "Bali": ["Denpasar", "Badung", "Gianyar"],
    "Sumatera Utara": ["Medan", "Binjai", "Deli Serdang"],
    "Sulawesi Selatan": ["Makassar", "Gowa", "Maros"]
}

for i, cust_id in enumerate(customer_ids):
    gender = random.choice(["L", "P"])
    if gender == "L":
        full_name = fake.name_male()
    else:
        full_name = fake.name_female()
    
    # Registration Date between 2023-01-01 and 2026-06-30
    reg_date = fake.date_between(start_date="-3y", end_date="-6m")
    
    # Birth Date (18 to 70 years old)
    birth_date = fake.date_of_birth(minimum_age=18, maximum_age=70)
    
    # Generate 16-digit Indonesian NIK
    # 2 digit prov + 2 digit kab + 2 digit kec + 6 digit tgl/bln/thn lahir + 4 digit counter
    clean_nik = f"3271{random.randint(10, 99)}{random.randint(1000000000, 9999999999)}"
    
    # Generate Indonesian Mobile Phone
    phone_prefix = random.choice(["0812", "0813", "0821", "0852", "0857", "0878", "0896"])
    clean_phone = f"{phone_prefix}{random.randint(10000000, 99999999)}"
    
    # --- INJECT INTENTIONAL DIRTY DATA (ANO-03, ANO-02) ---
    rand_anomaly = random.random()
    nik_val = clean_nik
    phone_val = clean_phone
    birth_val = birth_date.strftime("%Y-%m-%d")
    
    if rand_anomaly < 0.03:
        # Dirty NIK: 14 digits (Too short)
        nik_val = clean_nik[:14]
    elif rand_anomaly < 0.05:
        # Dirty NIK: formatted with hyphens
        nik_val = f"{clean_nik[:6]}-{clean_nik[6:12]}-{clean_nik[12:]}"
    elif rand_anomaly < 0.07:
        # Non-numeric character in NIK
        nik_val = clean_nik[:14] + "AB"
        
    rand_phone = random.random()
    if rand_phone < 0.04:
        # Prefix with +62
        phone_val = "+62 " + clean_phone[1:]
    elif rand_phone < 0.08:
        # Prefix with 62 without plus
        phone_val = "62" + clean_phone[1:]
    elif rand_phone < 0.10:
        # Dirty phone: landline or too short
        phone_val = f"021-{random.randint(100000, 999999)}"
        
    rand_date = random.random()
    if rand_date < 0.04:
        # Mixed date format: DD/MM/YYYY
        birth_val = birth_date.strftime("%d/%m/%Y")
    elif rand_date < 0.06:
        # Anomaly: Future birth date!
        birth_val = (datetime.now() + timedelta(days=365)).strftime("%Y-%m-%d")
        
    email = f"{full_name.lower().replace(' ', '.').replace(',', '')}{random.randint(10, 99)}@gmail.com"
    
    customers.append({
        "customer_id": cust_id,
        "nik": nik_val,
        "full_name": full_name,
        "gender": gender,
        "birth_date": birth_val,
        "phone_number": phone_val,
        "email": email,
        "registration_date": reg_date.strftime("%Y-%m-%d")
    })

df_customers = pd.DataFrame(customers)
crm_cust_path = os.path.join(CRM_DIR, "crm_customers.csv")
df_customers.to_csv(crm_cust_path, index=False)
print(f"  -> Generated {len(df_customers)} CRM customers (with dirty NIK & phone anomalies): {crm_cust_path}")

# ----------------------------------------------------------------------
# 5. CRM CUSTOMER ADDRESSES (crm_customer_addresses.csv) - SCD TYPE 2 ENABLER
# ----------------------------------------------------------------------
print("\n[5/7] Generating Customer Addresses (with Multi-Address SCD Type 2 Lifecycle)...")

addresses = []
addr_counter = 1

for cust in customers:
    cust_id = cust["customer_id"]
    prov = random.choice(list(provinces_cities.keys()))
    city = random.choice(provinces_cities[prov])
    street = f"Jl. {fake.street_name()} No. {random.randint(1, 150)}"
    postal = f"{random.randint(10000, 99999)}"
    reg_dt = cust["registration_date"]
    
    # Primary address established on registration date
    addresses.append({
        "address_id": f"ADDR-{addr_counter:06d}",
        "customer_id": cust_id,
        "address_street": street,
        "city": city,
        "province": prov,
        "postal_code": postal,
        "effective_date": reg_dt
    })
    addr_counter += 1
    
    # ANO-06: 15% of customers relocated to a different city/province at a later date (SCD Type 2)
    if random.random() < 0.15:
        # Pick a different province
        other_provs = [p for p in provinces_cities.keys() if p != prov]
        new_prov = random.choice(other_provs)
        new_city = random.choice(provinces_cities[new_prov])
        new_street = f"Jl. {fake.street_name()} No. {random.randint(1, 200)}"
        new_postal = f"{random.randint(10000, 99999)}"
        
        # Effective date 6 to 18 months after registration
        reg_dt_obj = datetime.strptime(reg_dt, "%Y-%m-%d")
        move_dt = reg_dt_obj + timedelta(days=random.randint(180, 540))
        if move_dt > datetime.now():
            move_dt = datetime.now() - timedelta(days=30)
            
        addresses.append({
            "address_id": f"ADDR-{addr_counter:06d}",
            "customer_id": cust_id,
            "address_street": new_street,
            "city": new_city,
            "province": new_prov,
            "postal_code": new_postal,
            "effective_date": move_dt.strftime("%Y-%m-%d")
        })
        addr_counter += 1

df_addresses = pd.DataFrame(addresses)
crm_addr_path = os.path.join(CRM_DIR, "crm_customer_addresses.csv")
df_addresses.to_csv(crm_addr_path, index=False)
print(f"  -> Generated {len(df_addresses)} address records ({len(df_addresses) - len(df_customers)} SCD2 moves): {crm_addr_path}")

# ----------------------------------------------------------------------
# 6. POS TRANSACTIONS (pos_transactions.csv)
# ----------------------------------------------------------------------
print("\n[6/7] Generating POS Transactions (with Injected Duplicates & Dirty Dates)...")

NUM_TRANSACTIONS = 8000
transactions = []
payment_methods = ["Tunai", "QRIS", "Kartu Debit BCA", "Kartu Debit Mandiri", "Kartu Kredit", "GoPay/ShopeePay"]

store_ids = df_stores["store_id"].tolist()
valid_cust_ids = [c["customer_id"] for c in customers]

start_trx_date = datetime(2025, 1, 1)
end_trx_date = datetime(2026, 11, 20)
delta_days = (end_trx_date - start_trx_date).days

for i in range(1, NUM_TRANSACTIONS + 1):
    random_days = random.randint(0, delta_days)
    trx_datetime = start_trx_date + timedelta(days=random_days, seconds=random.randint(28800, 75600)) # 08:00 to 21:00
    
    store_id = random.choice(store_ids)
    
    # 65% member customers, 35% non-members (NULL customer_id to test Unknown Member handling)
    if random.random() < 0.65:
        cust_id = random.choice(valid_cust_ids)
    else:
        cust_id = None
        
    trx_id = f"TRX-{trx_datetime.strftime('%Y%m%d')}-{store_id[-3:]}-{i:05d}"
    pay_method = random.choice(payment_methods)
    
    # --- INJECT INTENTIONAL DIRTY DATA (ANO-02: Mixed Date Formats) ---
    rand_date = random.random()
    if rand_date < 0.05:
        # Format DD/MM/YYYY
        date_str = trx_datetime.strftime("%d/%m/%Y %H:%M:%S")
    elif rand_date < 0.08:
        # Date only without time
        date_str = trx_datetime.strftime("%Y-%m-%d")
    elif rand_date < 0.09:
        # Malformed date string
        date_str = "INVALID_DATE_SYNC"
    else:
        date_str = trx_datetime.strftime("%Y-%m-%d %H:%M:%S")
        
    transactions.append({
        "transaction_id": trx_id,
        "store_id": store_id,
        "customer_id": cust_id,
        "transaction_date": date_str,
        "payment_method": pay_method
    })

# --- INJECT INTENTIONAL DIRTY DATA (ANO-01: Cashier Duplicate Sync) ---
# Duplicate ~160 transactions (2%)
duplicates_to_inject = random.sample(transactions, 160)
transactions.extend(duplicates_to_inject)
random.shuffle(transactions)

df_transactions = pd.DataFrame(transactions)
pos_trx_path = os.path.join(POS_DIR, "pos_transactions.csv")
df_transactions.to_csv(pos_trx_path, index=False)
print(f"  -> Generated {len(df_transactions)} POS transactions (including 160 duplicate syncs): {pos_trx_path}")

# ----------------------------------------------------------------------
# 7. POS TRANSACTION ITEMS (pos_transaction_items.csv)
# ----------------------------------------------------------------------
print("\n[7/7] Generating POS Transaction Items (with Injected Orphan SKUs & Negative Qty)...")

valid_skus = df_products["product_sku"].tolist()
sku_price_map = dict(zip(df_products["product_sku"], df_products["unit_price"]))

items = []
item_counter = 1

# Extract unique transaction IDs from df_transactions
unique_trx_ids = df_transactions["transaction_id"].unique().tolist()

for trx_id in unique_trx_ids:
    # Each transaction has between 1 and 5 distinct line items
    num_items = random.choices([1, 2, 3, 4, 5], weights=[0.25, 0.35, 0.20, 0.12, 0.08])[0]
    selected_skus = random.sample(valid_skus, min(num_items, len(valid_skus)))
    
    for sku in selected_skus:
        base_price = sku_price_map[sku]
        qty = random.choices([1, 2, 3, 4, 5, 10], weights=[0.50, 0.25, 0.12, 0.07, 0.04, 0.02])[0]
        discount = random.choices([0.0, 5.0, 10.0, 15.0, 20.0], weights=[0.70, 0.12, 0.10, 0.05, 0.03])[0]
        
        # --- INJECT INTENTIONAL DIRTY DATA (ANO-04, ANO-05) ---
        sku_val = sku
        qty_val = qty
        price_val = base_price
        
        rand_anomaly = random.random()
        if rand_anomaly < 0.015:
            # ANO-05: Orphan SKU (Not found in CRM master catalog)
            sku_val = random.choice(["SKU-GHOST-999", "SKU-ORPHAN-000", "SKU-UNREGISTERED-888"])
        elif rand_anomaly < 0.025:
            # ANO-04: Negative Quantity
            qty_val = -1 * random.randint(1, 5)
        elif rand_anomaly < 0.030:
            # ANO-04: Zero Quantity
            qty_val = 0
        elif rand_anomaly < 0.035:
            # ANO-04: Zero or Negative Price
            price_val = 0.0
            
        items.append({
            "item_id": item_counter,
            "transaction_id": trx_id,
            "product_sku": sku_val,
            "quantity": qty_val,
            "unit_price": price_val,
            "discount_pct": discount
        })
        item_counter += 1

df_items = pd.DataFrame(items)
pos_items_path = os.path.join(POS_DIR, "pos_transaction_items.csv")
df_items.to_csv(pos_items_path, index=False)
print(f"  -> Generated {len(df_items)} POS transaction items (with orphan SKUs and negative qty): {pos_items_path}")

# ----------------------------------------------------------------------
# SUMMARY STATISTICS
# ----------------------------------------------------------------------
print("\n" + "=" * 70)
print("  DATA GENERATION COMPLETED SUCCESSFULLY")
print("=" * 70)
print(f"1. POS Stores              : {len(df_stores):>7,d} rows ({pos_stores_path})")
print(f"2. POS Transactions        : {len(df_transactions):>7,d} rows ({pos_trx_path})")
print(f"3. POS Transaction Items   : {len(df_items):>7,d} rows ({pos_items_path})")
print(f"4. CRM Master Products     : {len(df_products):>7,d} rows ({crm_products_path})")
print(f"5. CRM Loyalty Tiers       : {len(df_tiers):>7,d} rows ({crm_tiers_path})")
print(f"6. CRM Customers           : {len(df_customers):>7,d} rows ({crm_cust_path})")
print(f"7. CRM Customer Addresses  : {len(df_addresses):>7,d} rows ({crm_addr_path})")
print("=" * 70)
