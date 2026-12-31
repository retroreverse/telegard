unit Events;

{ Resident unit RES04.  Scheduled event (EVENTS.DAT) timing.  Telegard 2.5
  kept checkeventday/checkeventtime/checkevents in COMMON using real-number
  timers; 3.01 rewrites them over Unix times from TIMEJUNK. }

{$A+,B+,F+,G-,I-,R-,S-,V-}

interface

uses
  Common, TimeJunk;

function withinday(t: LongInt): Boolean;
function checkeventtime(i: Integer): Boolean;
function nextevent(chat: Boolean): Integer;
function checkevents(c: Char): Integer;
function eventtime(i: Integer): LongInt;
function eventwhen(i: Integer): String;
function eventstart(i: Integer): String;
function eventleft(i: Integer): String;

implementation
uses CUSER;


{ Update today during withinday. }
function withinday(t: LongInt): Boolean;
var today: LongInt;  { Today for withinday }
begin
  today := rtime;
  withinday := (t >= today) and (today + 86400 >= t);
end;

{ Check eventtime and update dt.dow. }
function checkeventtime(i: Integer): Boolean;
var ok: Boolean;  { Result of intime }
    dt: datetimerec;  { Working datetimerec record }
begin
  ok := False;
  with Common.EventList^[i] do
    if (not Config.multinode) or (node = 0) or (NodeNumber = node) then
      if (execdays <> 0) then
        if (eventtime(i) <= ltime) and (etype <> 'C') and (etype <> 'A') then
          ok := True
        else begin
          getdatetime(dt);
          if ((exectime + duration) mod 1440 < exectime) then
            if (dt.dow = 0) then dt.dow := 6 else Dec(dt.dow);
          if (execdays and (1 shl (6 - dt.dow)) <> 0) then
            if (duration = 0) then
              ok := intime(ltime, exectime, exectime + 1) and (ltime - lastexec > 60)
            else
              ok := intime(ltime, exectime, exectime + duration)
          else
            ok := False;
        end;
  checkeventtime := ok;
end;

{ Find the next scheduled event. }
function nextevent(chat: Boolean): Integer;
var i: Integer;
    t, best: LongInt;  { T and best for nextevent }
    ok: Boolean;
begin
  best := $7FFFFFFF;
  nextevent := -1;
  for i := 0 to 15 do
    with Common.EventList^[i] do
      if (active in flags) and (desc <> '') then
        if not ((etype = 'C') or ((etype = 'A') and (not chat))) then
          if (not Config.multinode) or (node = 0) or (NodeNumber = node) then begin
            t := eventtime(i);
            ok := (monthly in flags) or (execdays <> 0);
            if (ok) and (etype = 'A') then
              ok := not aacs(execdata);
            if (ok) then
              if (t < best) then begin
                best := t;
                nextevent := i;
              end;
          end;
end;

{ Check the schedule for events due to run. }
function checkevents(c: Char): Integer;
var i: Integer;
begin
  checkevents := -1;
  for i := 1 to 15 do
    with Common.EventList^[i] do
      if (etype = c) and (desc <> '') and (active in flags) then
        if (checkeventtime(i)) then begin
          checkevents := i;
          Exit;
        end;
end;

{ Calculate the event time. }
function eventtime(i: Integer): LongInt;
var dt: datetimerec;  { Working datetimerec record }
    hh, mm: Word;  { Hh and mm for eventtime }
    b: Boolean;
begin
  with Common.EventList^[i] do begin
    hh := exectime div 60;
    mm := exectime mod 60;
    if (ltime < lastexec) or (forced in flags) then
      unix2dt(lastexec, dt)
    else
      unix2dt(ltime, dt);
    if (monthly in flags) then begin
      b := False;
      if (execdays < dt.day) then
        b := True
      else if (execdays = dt.day) then begin
        if (dt.hour > hh) then b := True;
        if (dt.hour = hh) and (dt.min >= mm) then b := True;
      end;
      if (b) then incmonth(dt);
      dt.day := execdays;
    end else begin
      b := False;
      if ((1 shl (6 - dt.dow)) and execdays = 0) then
        b := True
      else begin
        if (dt.hour > hh) then b := True;
        if (dt.hour = hh) and (dt.min >= mm) then b := True;
      end;
      if (execdays = 0) then b := False;
      if (b) then begin
        dt.dow := (dt.dow + 1) mod 7;
        incday(dt);
        while ((1 shl (6 - dt.dow)) and Common.EventList^[i].execdays = 0) do begin
          dt.dow := (dt.dow + 1) mod 7;
          incday(dt);
        end;
      end;
    end;
  end;
  dt.hour := hh;
  dt.min := mm;
  dt.sec := 0;
  dt.sec100 := 0;
  dt.dow := 7;
  eventtime := dt2unix(dt);
end;

{ Evaluate eventwhen using Common and EventList. }
function eventwhen(i: Integer): String;
var t, d: LongInt;
begin
  with Common.EventList^[i] do begin
    t := eventtime(i);
    d := t - ltime;
    if (withinday(t)) then
      eventwhen := strftimel('%H:%n', d)
    else
      eventwhen := strftimel('%m/%d', t);
  end;
end;

{ Determine the scheduled start of the event. }
function eventstart(i: Integer): String;
begin
  with Common.EventList^[i] do
    eventstart := cstrl(exectime div 60) + ':' + zeropad(exectime mod 60, 2);
end;

{ Update now during eventleft. }
function eventleft(i: Integer): String;
var dt: datetimerec;  { Working datetimerec record }
    r, now: LongInt;  { R and now for eventleft }
begin
  getdatetime(dt);
  now := 60 * dt.hour + dt.min;
  r := -now + Common.EventList^[i].exectime + Common.EventList^[i].duration;
  if (Common.EventList^[i].exectime > now) then r := r - 1440;
  eventleft := cstrl(r div 60) + ':' + zeropad(r mod 60, 2);
end;

end.
