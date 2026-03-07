-module(rate_limiter).
-behaviour(gen_server).

%% API
-export([start_link/1, allow_request/1]).

%% gen_server callbacks
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).

-record(bucket, {tokens = 0.0 :: float(), last_time = 0 :: integer(), locked_until = 0 :: integer()}).
-record(state, {rate :: float(), burst :: float(), cooldown_ms :: integer(), buckets :: map()}).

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
    %% cooldown in milliseconds after a rate-limited event (default 2 minutes)
    CooldownMs = maps:get(cooldown_ms, Opts, 2 * 60 * 1000),
    State = #state{rate = Rate, burst = Burst, cooldown_ms = CooldownMs, buckets = #{}},
    %% periodic cleanup timer (every 60s)
    erlang:send_after(60000, self(), cleanup),
    {ok, State}.

handle_call({allow, Key}, _From, State = #state{rate = Rate, burst = Burst, cooldown_ms = CooldownMs, buckets = Buckets}) ->
    Now = erlang:monotonic_time(millisecond),
    Bucket0 = maps:get(Key, Buckets, #bucket{tokens = Burst, last_time = Now, locked_until = 0}),
    logger:info("rate_limiter: allow request ~p now=~p tokens=~p last=~p locked_until=~p", [Key, Now, Bucket0#bucket.tokens, Bucket0#bucket.last_time, Bucket0#bucket.locked_until]),
    %% if currently in lockout window, deny immediately
    case Now < Bucket0#bucket.locked_until of
        true ->
            logger:warning("rate_limiter: request denied (locked) ~p until ~p", [Key, Bucket0#bucket.locked_until]),
            {reply, {error, rate_limited}, State};
        false -> ok
    end,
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
            NB = #bucket{tokens = Rem, last_time = Now, locked_until = 0},
            NBuckets = maps:put(Key, NB, Buckets),
            NewState = State#state{buckets = NBuckets},
            logger:info("rate_limiter: allow granted ~p rem=~p", [Key, Rem]),
            {reply, {ok, Rem}, NewState};
        false ->
            %% set a lockout so subsequent spamming is blocked for cooldown_ms
            LockedUntil = Now + CooldownMs,
            NB = Bucket0#bucket{locked_until = LockedUntil, last_time = Now},
            NBuckets = maps:put(Key, NB, Buckets),
            NewState = State#state{buckets = NBuckets},
            logger:warning("rate_limiter: rate_limited ~p locked_until=~p", [Key, LockedUntil]),
            {reply, {error, rate_limited}, NewState}
    end;
handle_call(_Other, _From, State) ->
    {reply, {error, bad_request}, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(cleanup, State = #state{buckets = Buckets}) ->
    Now = erlang:monotonic_time(millisecond),
    %% keep only buckets seen within 5 minutes
    KeepMs = 5 * 60 * 1000,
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
