import os
import psycopg

def get_conn():
    host = os.getenv('POSTGRES_HOST')
    db = os.getenv('POSTGRES_DB', 'broker')
    user = os.getenv('POSTGRES_USER')
    pwd = os.getenv('POSTGRES_PASSWORD')
    # Azure PG requires SSL
    return psycopg.connect(host=host, dbname=db, user=user, password=pwd, sslmode='require')

SCHEMA_SQL = """
create table if not exists users (
  id uuid primary key default gen_random_uuid(),
  email text unique not null,
  created_at timestamptz not null default now()
);

create table if not exists accounts (
  user_id uuid primary key references users(id) on delete cascade,
  currency text not null default 'usd',
  balance_cents bigint not null default 0,
  updated_at timestamptz not null default now()
);

create table if not exists transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users(id) on delete cascade,
  type text not null check (type in ('deposit','withdrawal','trade','pnl')),
  amount_cents bigint not null,
  currency text not null default 'usd',
  status text not null default 'posted',
  reference text,
  created_at timestamptz not null default now()
);
"""

def ensure_schema():
    with get_conn() as conn:
        with conn.cursor() as cur:
            # enable pgcrypto for gen_random_uuid() if available
            try:
                cur.execute("create extension if not exists pgcrypto")
            except Exception:
                pass
            cur.execute(SCHEMA_SQL)
            conn.commit()

def get_or_create_user(email: str):
    ensure_schema()
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("insert into users(email) values(%s) on conflict(email) do update set email=excluded.email returning id", (email,))
            user_id = cur.fetchone()[0]
            cur.execute("insert into accounts(user_id) values(%s) on conflict(user_id) do nothing", (user_id,))
            conn.commit()
            return user_id

def get_balance(email: str):
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("select a.balance_cents, a.currency from accounts a join users u on u.id=a.user_id where u.email=%s", (email,))
            row = cur.fetchone()
            if not row:
                return 0, 'usd'
            return row[0], row[1]

def post_transaction(email: str, ttype: str, amount_cents: int, currency: str='usd', reference: str|None=None):
    user_id = get_or_create_user(email)
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("insert into transactions(user_id,type,amount_cents,currency,reference) values(%s,%s,%s,%s,%s)", (user_id, ttype, amount_cents, currency, reference))
            if ttype == 'deposit':
                cur.execute("update accounts set balance_cents = balance_cents + %s, updated_at=now() where user_id=%s", (amount_cents, user_id))
            elif ttype == 'withdrawal':
                cur.execute("update accounts set balance_cents = balance_cents - %s, updated_at=now() where user_id=%s", (amount_cents, user_id))
            conn.commit()

