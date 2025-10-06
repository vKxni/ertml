# Ertml 

A pure Erlang web server without any dependencies. With access to a HTML & CSS frontend.

### Server

```bash
chmod +x start.sh && ./start.sh
```

The server will start on port 8080. You can change the port in `src/ertml.erl`.

### Creating a new route

```erlang
src/handlers/new_handler.erl

-module(new_handler).
-export([handle/2]).

handle(list, _Request) -> 
    Data = #{
        status => <<"success">>,
        users => [
            #{name => <<"Max">>, age => 25},
            #{name => <<"Anna">>, age => 30}
        ]
    },
    response:json(200, Data);

handle(create, _Request) -> % This is the route "/api/users/create"
    Data = #{
        status => <<"success">>,
        message => <<"User created">>
    },
    response:json(200, Data).
```

`src/router.erl`
```erlang
routes() ->
    [
        {...}

        {<<"/api/users">>, new_handler, list},      % NEW!
        {<<"/api/users/create">>, new_handler, create}, % NEW!

       
    ].
```