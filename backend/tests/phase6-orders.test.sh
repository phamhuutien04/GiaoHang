#!/bin/bash

# Phase 6 Order Management API Test Script
# Kiểm tra tất cả endpoints liên quan đến tạo và quản lý đơn hàng

set -e

BASE_URL="http://localhost:3000/api"
TOKEN="your_jwt_token_here"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== Phase 6: Order Management API Tests ===${NC}\n"

# Test 1: Get Available Services
echo -e "${BLUE}Test 1: Get Available Services${NC}"
echo "GET /api/services?city=Bình%20Dương&weightKg=1"
curl -X GET "$BASE_URL/services?city=Bình%20Dương&weightKg=1" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Accept: application/json" \
  -w "\nStatus: %{http_code}\n\n" 2>/dev/null | jq '.'

# Test 2: Calculate Price Quote
echo -e "${BLUE}Test 2: Calculate Price (POST /api/services/quotes)${NC}"
QUOTE_RESPONSE=$(curl -s -X POST "$BASE_URL/services/quotes" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $TOKEN" \
  -d '{
    "serviceId": 1,
    "city": "Bình Dương",
    "pickup": {
      "latitude": 10.8949,
      "longitude": 106.7544
    },
    "delivery": {
      "latitude": 10.8863,
      "longitude": 106.7672
    },
    "package": {
      "description": "Tài liệu quan trọng",
      "weightKg": 0.5,
      "lengthCm": 20,
      "widthCm": 15,
      "heightCm": 10
    },
    "discountCode": null
  }' \
  -w "\nStatus: %{http_code}\n")

echo "$QUOTE_RESPONSE" | jq '.'
QUOTE_ID=$(echo "$QUOTE_RESPONSE" | jq -r '.quoteId' 2>/dev/null || echo "")
echo -e "${GREEN}Quote ID: $QUOTE_ID${NC}\n"

# Test 3: Create Order
echo -e "${BLUE}Test 3: Create Order (POST /api/orders)${NC}"
ORDER_RESPONSE=$(curl -s -X POST "$BASE_URL/orders" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $TOKEN" \
  -d "{
    \"quoteId\": \"$QUOTE_ID\",
    \"pickupAddressId\": 5,
    \"deliveryAddressId\": 6,
    \"senderName\": \"Nguyễn Minh An\",
    \"senderPhone\": \"0901234567\",
    \"recipientName\": \"Lê Thu Hà\",
    \"recipientPhone\": \"0987654321\",
    \"paymentMethod\": \"wallet\",
    \"codAmount\": 100000,
    \"notes\": \"Giao hàng lúc 14h-16h\"
  }" \
  -w "\nStatus: %{http_code}\n")

echo "$ORDER_RESPONSE" | jq '.'
ORDER_ID=$(echo "$ORDER_RESPONSE" | jq -r '.order.id' 2>/dev/null || echo "")
ORDER_CODE=$(echo "$ORDER_RESPONSE" | jq -r '.order.orderCode' 2>/dev/null || echo "")
echo -e "${GREEN}Order ID: $ORDER_ID, Order Code: $ORDER_CODE${NC}\n"

# Test 4: List Orders
echo -e "${BLUE}Test 4: List Orders (GET /api/orders)${NC}"
curl -s -X GET "$BASE_URL/orders?page=1&limit=20&status=pending" \
  -H "Authorization: Bearer $TOKEN" \
  -w "\nStatus: %{http_code}\n" | jq '.'

# Test 5: Get Order Detail
echo -e "${BLUE}Test 5: Get Order Detail (GET /api/orders/:id)${NC}"
if [ ! -z "$ORDER_ID" ] && [ "$ORDER_ID" != "null" ]; then
  curl -s -X GET "$BASE_URL/orders/$ORDER_ID" \
    -H "Authorization: Bearer $TOKEN" \
    -w "\nStatus: %{http_code}\n" | jq '.'
else
  echo -e "${RED}Error: ORDER_ID not found from previous response${NC}"
fi

# Test 6: Search Order
echo -e "${BLUE}Test 6: Search Order (GET /api/orders/search/:query)${NC}"
if [ ! -z "$ORDER_CODE" ] && [ "$ORDER_CODE" != "null" ]; then
  curl -s -X GET "$BASE_URL/orders/search/SM-20261029" \
    -H "Authorization: Bearer $TOKEN" \
    -w "\nStatus: %{http_code}\n" | jq '.'
else
  echo -e "${RED}Error: ORDER_CODE not found${NC}"
fi

# Test 7: Get Order Status History
echo -e "${BLUE}Test 7: Get Status History (GET /api/orders/:id/status-history)${NC}"
if [ ! -z "$ORDER_ID" ] && [ "$ORDER_ID" != "null" ]; then
  curl -s -X GET "$BASE_URL/orders/$ORDER_ID/status-history" \
    -H "Authorization: Bearer $TOKEN" \
    -w "\nStatus: %{http_code}\n" | jq '.'
else
  echo -e "${RED}Error: ORDER_ID not found${NC}"
fi

# Test 8: Cancel Order (requires different order or non-completed order)
echo -e "${BLUE}Test 8: Cancel Order (PATCH /api/orders/:id/cancel)${NC}"
echo "Note: This test will FAIL if order was already processed"
if [ ! -z "$ORDER_ID" ] && [ "$ORDER_ID" != "null" ]; then
  curl -s -X PATCH "$BASE_URL/orders/$ORDER_ID/cancel" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer $TOKEN" \
    -d '{"reason": "Changed my mind"}' \
    -w "\nStatus: %{http_code}\n" | jq '.'
else
  echo -e "${RED}Error: ORDER_ID not found${NC}"
fi

echo -e "${BLUE}=== All Tests Completed ===${NC}\n"
