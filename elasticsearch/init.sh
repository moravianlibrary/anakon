#!/bin/sh

echo "Preparing Alpine environment..."
# Install curl quickly and quietly without caching the package list
apk add --quiet --no-cache curl

echo "Waiting for Elasticsearch to be ready..."
until curl -s -u "$ELASTIC_USER:$ELASTIC_PASSWORD" "$ELASTIC_URL/_cluster/health" | grep -E '"status":"(green|yellow)"'; do
  sleep 2
done

echo -e "\nStarting Elasticsearch initialization..."
curl -sS -X PUT "$ELASTIC_URL/$ELASTIC_INDEX" \
    -u "$ELASTIC_USER:$ELASTIC_PASSWORD" \
    -H "Content-Type: application/json" \
    --data-binary @/app/index-settings.json

echo -e "\n\nAdding users..."

echo "> Adding read-write user..."
curl -s -X POST "$ELASTIC_URL/_security/role/index_writer" \
    -u "$ELASTIC_USER:$ELASTIC_PASSWORD" \
    -H "Content-Type: application/json" \
    -d '{
        "indices": [{
            "names": [ "*" ],
            "privileges": [ "create_index", "write", "read" ]
        }]
    }'

curl -s -X POST "$ELASTIC_URL/_security/user/anakon-rw" \
    -u "$ELASTIC_USER:$ELASTIC_PASSWORD" \
    -H "Content-Type: application/json" \
    -d '{
        "password" : "'"$USER_RW_PASSWORD"'",
        "roles" : [ "index_writer" ],
        "full_name" : "Read Write User"
    }'

echo -e "\n\n> Adding read-only user..."
curl -s -X POST "$ELASTIC_URL/_security/user/anakon-read" \
    -u "$ELASTIC_USER:$ELASTIC_PASSWORD" \
    -H "Content-Type: application/json" \
    -d '{
        "password" : "'"$USER_READ_PASSWORD"'",
        "roles" : [ "viewer" ],
        "full_name" : "Read Only User"
    }'

echo -e "\n\n> Adding kibana user..."
curl -s -X POST "$ELASTIC_URL/_security/user/anakon-kibana" \
    -u "$ELASTIC_USER:$ELASTIC_PASSWORD" \
    -H "Content-Type: application/json" \
    -d '{
        "password" : "'"$USER_KIBANA_PASSWORD"'",
        "roles" : [ "kibana_admin" ],
        "full_name" : "Kibana Admin User"
    }'

echo -e "\n\nInitialization complete!"