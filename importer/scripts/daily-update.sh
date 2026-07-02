#!/bin/bash

trap 'exit 130' INT

echo "update profiles:" $UPDATE_PROFILES

cd /app
mkdir -p ./logs

for profile in $UPDATE_PROFILES; do
    
    echo "running for profile:" $profile

    java -jar ./anakon-data-pipeline.jar \
        run remote \
        @profiles/update/${profile}.prof \
        --output ./data/update/ \
        --config config.properties

    echo -e "--------\n"

done

echo -e "===========\n"

echo "aleph profiles:" $ALEPH_PROFILES

for profile in $ALEPH_PROFILES; do
    
    echo "running for profile:" $profile

    java -jar ./anakon-data-pipeline.jar \
        run remote aleph \
        @profiles/update/${profile}.prof \
        --output ./data/update/ \
        --config config.properties

    echo -e "--------\n"

done