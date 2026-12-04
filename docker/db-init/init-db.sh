#!/bin/bash
set -euo pipefail

export LANG=C.UTF-8
export LC_ALL=C.UTF-8

SQLCMD="/opt/mssql-tools18/bin/sqlcmd"
DB_HOST="${DB_HOST:-sqlserver}"
DB_NAME="${DB_NAME:-VnuaCareDB}"
SA_PASS="${MSSQL_SA_PASSWORD:?MSSQL_SA_PASSWORD is required}"

echo "[db-init] Dang cho SQL Server (${DB_HOST}:1433) san sang..."
for i in $(seq 1 60); do
  if "$SQLCMD" -S "${DB_HOST},1433" -U sa -P "$SA_PASS" -C -Q "SELECT 1" >/dev/null 2>&1; then
    echo "[db-init] SQL Server da san sang!"
    break
  fi
  if [ "$i" -eq 60 ]; then
    echo "[db-init] Loi: Khong ket noi duoc toi SQL Server sau 60 lan thu."
    exit 1
  fi
  sleep 2
done

echo "[db-init] Kiem tra va tao database [${DB_NAME}] neu chua ton tai..."
"$SQLCMD" -S "${DB_HOST},1433" -U sa -P "$SA_PASS" -C \
  -Q "IF DB_ID(N'${DB_NAME}') IS NULL CREATE DATABASE [${DB_NAME}];"

TABLE_EXISTS=$("$SQLCMD" -S "${DB_HOST},1433" -U sa -P "$SA_PASS" -d "$DB_NAME" -C -h -1 -W \
  -Q "SET NOCOUNT ON; SELECT CASE WHEN OBJECT_ID(N'dbo.vc_users', N'U') IS NOT NULL THEN 1 ELSE 0 END;" | tr -d '[:space:]')

if [ "$TABLE_EXISTS" = "1" ]; then
  echo "[db-init] Database [${DB_NAME}] da co bang dbo.vc_users -> Bo qua nap du lieu mau (giu nguyen du lieu cu)."
else
  echo "[db-init] Dang khoi tao 25 bang + du lieu mau cho [${DB_NAME}] tu /init/init.sql..."
  "$SQLCMD" -S "${DB_HOST},1433" -U sa -P "$SA_PASS" -d "$DB_NAME" -C -f 65001 -b -i /init/init.sql
  echo "[db-init] Khoi tao database [${DB_NAME}] thanh cong!"
fi
