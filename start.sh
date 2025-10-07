#!/bin/bash

# Create ebin directory if it doesn't exist
mkdir -p ebin

echo "Compiling Erlang files"

# Compile all Erlang files in src and src/handlers directories
erlc -o ebin src/*.erl src/handlers/*.erl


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