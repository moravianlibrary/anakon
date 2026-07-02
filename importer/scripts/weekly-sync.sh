#!/bin/bash

trap 'exit 130' INT

echo "profiles:" $FULL_PROFILES

cd /app
mkdir -p ./logs

for profile in $FULL_PROFILES; do
    
    echo "running for profile:" $profile

    java -jar ./anakon-data-pipeline.jar \
        run remote \
        @profiles/full/${profile}.prof \
        --output ./data/full/ \
        --config config.properties

    echo -e "--------\n"

done