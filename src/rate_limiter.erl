-module(rate_limiter).
-behaviour(gen_server).

%% API
-export([start_link/1, allow_request/1]).

%% gen_server callbacks
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).

-record(bucket, {tokens = 0.0 :: float(), last_time = 0 :: integer()}).
-record(state, {rate :: float(), burst :: float(), buckets :: map()}).

%%% Public
-spec start_link(Opts :: #{rate := float(), burst := float()}) -> {ok, pid()} | {error, any()}.
start_link(Opts) ->
    gen_server:start_link({local, rate_limiter}, ?MODULE, Opts, []).

-spec allow_request(Key :: term()) -> {ok, float()} | {error, rate_limited}.
allow_request(Key) ->
    gen_server:call(rate_limiter, {allow, Key}).

%%% gen_server callbacks
init(Opts) ->
    %% tokens per second (default 1/s)
    Rate = maps:get(rate, Opts, 1.0),
    %% max burst tokens
    Burst = maps:get(burst, Opts, 5.0),
    State = #state{rate = Rate, burst = Burst, buckets = #{}},
    %% periodic cleanup timer (every 60s)
    erlang:send_after(60000, self(), cleanup),
    {ok, State}.

handle_call({allow, Key}, _From, State = #state{rate = Rate, burst = Burst, buckets = Buckets}) ->
    Now = erlang:monotonic_time(millisecond),
    Bucket0 = maps:get(Key, Buckets, #bucket{tokens = Burst, last_time = Now}),
    ElapsedMs = Now - Bucket0#bucket.last_time,
    ElapsedSec = ElapsedMs / 1000.0,
    Refilled = Bucket0#bucket.tokens + ElapsedSec * Rate,
    NewTokens =
        case Refilled > Burst of
            true -> Burst;
            false -> Refilled
        end,
    case NewTokens >= 1.0 of
        true ->
            Rem = NewTokens - 1.0,
            NB = #bucket{tokens = Rem, last_time = Now},
            NBuckets = maps:put(Key, NB, Buckets),
            NewState = State#state{buckets = NBuckets},
            {reply, {ok, Rem}, NewState};
        false ->
            {reply, {error, rate_limited}, State}
    end;
handle_call(_Other, _From, State) ->
    {reply, {error, bad_request}, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(cleanup, State = #state{buckets = Buckets}) ->
    Now = erlang:monotonic_time(millisecond),
    %% keep only buckets seen within 120s
    KeepMs = 120000, % used to be way higher, lol
    NewBuckets = maps:filter(
        fun(_K, #bucket{last_time = LT}) -> (Now - LT) =< KeepMs end,
        Buckets
    ),
    erlang:send_after(60000, self(), cleanup),
    {noreply, State#state{buckets = NewBuckets}};
handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) -> ok.
code_change(_OldVsn, State, _Extra) -> {ok, State}.
