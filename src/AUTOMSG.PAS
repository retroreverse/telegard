unit AutoMsg;

{ Overlay 30: AUTOMSG.DAT auto-message display, entry and reply.
  Descends from Telegard 2.5 MAIL9 readamsg/wamsg. }

{$A+,B+,F+,G-,I+,O+,R-,S-,V-}

interface

uses Common, Common3;

procedure readamsg;
procedure replyamsg;
procedure wamsg(S: astr);

implementation
uses EMAIL, MSGBASE, MAIL3, MAILWRIT, MSGCTRL, LOGON2;


{ readamsg }
{ Read amsg using AUTOMSG.DAT. }
procedure readamsg;
var
  filv: Text;  { File opened using Config.datapath }
  s: astr;
  j: Integer;
begin
  j := 0;
  clearparams;
  Assign(filv, Config.datapath + 'AUTOMSG.DAT');
  OpenFile(filv, -1, 0);
  if IOResult <> 0 then
    lprintn(1812)
  else
  begin
    ReadLn(filv, s);
    if s[1] = '@' then
      if cso then
        s := LangStr(1139) + ' (' + Copy(s, 2, Length(s)) + ')'
      else
        s := LangStr(1139);
    setparam(1, s);
    lprintn(1810);
    repeat
      ReadLn(filv, s);
      if lenn(s) > j then j := lenn(s);
    until Eof(filv);
    if j >= ThisUser.linelen then j := ThisUser.linelen - 1;
    if j >= 80 then j := 79;
    OpenFile(filv, -1, 0);
    ReadLn(filv, s);
    lprint(mln(mci(LangStr(1811)), j));
    repeat
      ReadLn(filv, s);
      sprint(s);
    until Eof(filv);
    lprint(mln(mci(LangStr(1811)), j));
    Close(filv);
  end;
end;

{ wamsg }
{ Access AUTOMSG.DAT. }
procedure wamsg(S: astr);
var
  filvar: Text;  { File opened using Config.datapath }
  maxlines, i, j: Integer;  { Maxlines, i and j for wamsg }
  am: array[1..30] of astr;  { Am table for wamsg }
  n: astr;  { N for wamsg }
  c: Char;
begin
  for i := 1 to 30 do am[i] := '';
  n := ThisUser.name;
  if Pos(';', S) > 0 then
  begin
    if Pos('R;', S) > 0 then n := ThisUser.realname;
    Delete(S, 1, Pos(';', S));
  end;
  maxlines := value(S);
  if maxlines > 30 then maxlines := 30;
  if maxlines = 0 then maxlines := 30;
  if ramsg in ThisUser.ac then
    lprintn(1813)
  else
  begin
    abort := False;
    lprintn(1814);
    i := 0;
    repeat
      Inc(i);
      input('', am[i], 79, 0, 0);
    until (am[i] = '.') or (i = maxlines) or HangUp;
    if am[i] = '.' then Dec(i);
    j := i;
    nl;
    if j <> 0 then
    begin
      repeat
        abort := False;
        nl;
        for i := 1 to j do sprint(am[i]);
        nl;
        lpromptn(1815);
        onek(c, LangStr(1816) + ^M);
      until (LangChar($718, 3) <> c) or HangUp;
      if LangChar(1816, 2) <> c then
      begin
        if aacs(Config.anonpubpost) then
          if pynq(LangStr(1817), False) then
            n := '@' + n;
        Assign(filvar, Config.datapath + 'AUTOMSG.DAT');
        Rewrite(filvar);
        WriteLn(filvar, n);
        for i := 1 to j do WriteLn(filvar, am[i]);
        Close(filvar);
        lprintn(1818);
        syslog('Changed Auto-message to:');
        for i := 1 to j do syslog(am[i]);
      end
      else
        lprintn(1819);
    end
    else
      lprintn(1819);
  end;
end;

{ Reply to the author of the auto-message by private mail. }
{ Access AUTOMSG.DAT. }
procedure replyamsg;
var
  f: Text;  { File opened using Config.datapath }
  s: String;
  u: UserRec;  { Working UserRec record }
  s2: String;
  usernum: LongInt;  { Usernum from searchuser }
  saved: Integer;  { Saved for replyamsg }
  ok: Boolean;
begin
  saved := board;
  initbrd(0);
  PrintfOk := False;
  Assign(f, Config.datapath + 'AUTOMSG.DAT');
  OpenFile(f, -1, 0);
  if IOResult <> 0 then
    lprintn(1812)
  else
  begin
    ReadLn(f, s);
    if s[1] = '@' then
      lprintn(1821)
    else
    begin
      msglen := 0;
      while not Eof(f) do
      begin
        ReadLn(f, s2);
        addtext(s2 + ^M);
      end;
      Close(f);
      saved := board;
      initbrd(0);
      usernum := searchuser(s, False);
      if usernum < 0 then
        lprintn(1820)
      else if not okpost(True) then
      begin
        newmsg(False, ok);
        tostat := 9;
        substat := 8;
        edstat := 10;
        inputto(s, '', ok);
        ptl('Your auto-message', True, ok);
        setfrom('');
        inmsg(False, True, False, -1, usernum, ok);
        if ok then
        begin
          logpost(False);
          lprintn(1822);
        end;
      end;
    end;
  end;
  if saved = board then
    MsgGetRange
  else
    loadboard(saved);
end;

end.
