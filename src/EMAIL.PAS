unit EMAIL;

{ Overlay 31: private mail (message area 0) helpers and message base
  statistics.  Lists waiting mail, reads mail, sends mail to a user ("SYSOP"
  maps to the configured SysOp name) and totals all message areas. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

function mailwaiting: Boolean;
procedure readmail;
function email1(Area: Integer; ToName, Subj: String; Anon: Boolean): Boolean;
procedure ssmail(S: String);
function nummail: Integer;
procedure mbasestats;

implementation
uses MsgCtrl, MAIL3, MSGBASE, MAILWRIT, MSGKLUDG, LOGON2, MISC1;


function mailwaiting: Boolean;
var
  n, saved: Integer;
begin
  clearparams;
  saved := board;
  initbrd(0);
  lprintn($5CD);
  n := nummail;
  if n > 0 then nl;
  setparam(1, cstrl(n));
  if n = 0 then
    lprintn($5CE)
  else
    lprintn($5CF);
  initbrd(saved);
  mailwaiting := n <> 0;
end;

procedure readmail;
var
  saved: Integer;
  done: Boolean;
begin
  saved := board;
  initbrd(0);
  readmsg(done, 0, 2);
  initbrd(saved);
end;

function email1(Area: Integer; ToName, Subj: String; Anon: Boolean): Boolean;
var
  usernum: LongInt;
  saved: Integer;
  ok: Boolean;
begin
  ok := False;
  saved := board;
  initbrd(Area);
  if allcaps(ToName) = 'SYSOP' then
    ToName := Config.sysopname;
  ToName := trim(ToName);
  clearparams;
  setparam(1, ToName);
  usernum := searchuser(ToName, False);
  tostat := 10;
  substat := 10;
  edstat := 10;
  if (usernum < 0) and Anon then
    lprintn($5D5)
  else
  begin
    ok := True;
    if not Anon then
      ok := not okpost(True);
  end;
  if ok then
  begin
    newmsg(False, ok);
    if usernum < 0 then
      ToName := ''
    else
      tostat := 9;
    inputto(ToName, '', ok);
    if Subj <> '' then
    begin
      if Pos('~', Subj) > 0 then
        Subj := mci(Subj);
      Subj := Copy(Subj, 1, 71);
      substat := 9;
    end;
    ptl(Subj, False, ok);
    setfrom('');
    inmsg(Anon, False, False, 0, usernum, ok);
    if ok then
    begin
      logpost(False);
      setparam(1, msgto(msgptr, False));
      lprintn($5D6);
    end;
  end;
  if saved = board then
    MsgGetRange
  else
    initbrd(saved);
  email1 := ok;
end;

procedure ssmail(S: String);
var
  p: Integer;
  subj: String;
  ok: Boolean;
begin
  ok := False;
  subj := '';
  p := Pos(';', S);
  if p > 0 then
  begin
    subj := Copy(S, p + 1, 255);
    S := Copy(S, 1, p - 1);
    if subj <> '' then
      if subj[1] = '*' then
      begin
        ok := True;
        subj := Copy(subj, 2, 255);
      end;
  end;
  ok := email1(0, S, subj, ok);
end;

function nummail: Integer;
var
  i, n: Integer;
  s: String[100];
begin
  abort := False;
  n := 0;
  clearparams;
  for i := lomsg to himsg do
  begin
    loadmhead(i);
    if toyou and (curmsg <> -1) then
      if not (31 in mheader^.attr) then
      begin
        if n = 0 then
        begin
          lprintn($5D1);
          lprintn($5D2);
        end;
        setparam(1, cstrl(i));
        setparam(2, FormatTimeStamp('%d %b %Y  %I:%n%p', mheader^.date));
        setparam(3, msgfrom(mheader, False));
        setparam(4, msgsubj(mheader));
        if 31 in mheader^.attr then
          lprintacr(LangStr($5D3))
        else
          lprintacr(LangStr($5D4));
        Inc(n);
      end;
  end;
  nummail := n;
end;

procedure mbasestats;
var
  savepause: Byte;
  days, i, j, saved: Integer;
  msgs, flagged, totmsgs, totflagged, oldest: LongInt;
begin
  saved := board;
  savepause := pausemode;
  pausemode := 3;
  totmsgs := 0;
  totflagged := 0;
  abort := False;
  lprintn($5BE);
  lprintn($5BF);
  for i := 0 to numboards - 1 do
  begin
    initbrd(i);
    msgs := 0;
    flagged := 0;
    oldest := ltime;
    for j := lomsg to himsg do
    begin
      loadmhead(j);
      if curmsg <> -1 then
      begin
        Inc(msgs);
        if 0 in mheader^.attr then Inc(flagged);
        if mheader^.date < oldest then oldest := mheader^.date;
      end;
    end;
    setparam(1, cstrl(msgs));
    setparam(2, cstrl(flagged));
    setparam(3, percent(flagged, msgs));
    days := (ltime - oldest) div 84600;  { sic: not 86400 }
    if days = 0 then days := 1;
    if msgs = 0 then
      setparam(4, '0')
    else
      setparam(4, cstrl(days));
    setparam(5, cstrl(msgs div days) + LangChar($62, 1) +
      cstrl((msgs mod days) * 10 div days));
    if CurrentMsgArea.mbtype = 1 then
      lprintn($5C0)
    else
      lprintn($5C1);
    Inc(totmsgs, msgs);
    Inc(totflagged, flagged);
    wkey;
    if abort or next then Break;
  end;
  if not abort then
  begin
    setparam(1, cstrl(totmsgs));
    setparam(2, cstrl(totflagged));
    setparam(3, percent(totflagged, totmsgs));
    lprintn($5C2);
    lprintn($5C3);
  end;
  pausemode := savepause;
  loadboard(saved);
end;

end.
