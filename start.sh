#!/bin/bash

# Create ebin directory if it doesn't exist
mkdir -p ebin

echo "Compiling Erlang files"

# Compile with explicit file paths
erlc -o ebin src/handlers/api_handler.erl
erlc -o ebin src/handlers/home_handler.erl
erlc -o ebin src/handlers/ip_handler.erl
erlc -o ebin src/response.erl
erlc -o ebin src/router.erl
erlc -o ebin src/server.erl
erlc -o ebin src/ertml.erl

# Check if compilation was successful
if [ ! -f "ebin/ertml.beam" ]; then
    echo "Error: ertml.beam was not created!"
    exit 1
fi

echo "Compilation successful!"
echo "Found modules:"
ls ebin/*.beam

# Start the application
echo ""
echo "Starting HTTP server on port 8080..."
erl -pa ebin -noshell -eval "ertml:start()."