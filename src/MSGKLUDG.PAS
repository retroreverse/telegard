unit MsgKludg;

{ JAM message header fields and display. }
{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common, MsgCtrl;

const
  jamattr: array[0..31] of Byte = (
    40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55,
    56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71);

procedure showkludges;
function subjprefix(S: String; B: Boolean): String;
function msgdate(P: Pointer): String;
function fromaddr(P: PJamBuffer): String;
function toaddr(P: PJamBuffer): String;
function msgfrom(P: Pointer; B: Boolean): String;
function msgto(P: Pointer; B: Boolean): String;
function msgsubj(P: Pointer): String;
procedure showattach(P: PJamBuffer; List: Boolean; Width: Integer);
function msgattrs(P: PJamBuffer): String;
function outmessagetext(P: PJamBuffer; Reserved, Exporting, Clear, KeepCount: Boolean): Boolean;

implementation
uses GROUPS, MSGBASE;


{ Show kludges and update Field. }
procedure showkludges;
var
  S: String;
  Field: PJamSubfield;  { Field for showkludges }
  Index: Word;  { Index into Subfields }
begin
  SetC(CurrentMsgArea.Kludge_Color);
  S := '';
  Index := 1;
  while Index < PJamBuffer(mheader)^.Header.SubfieldLen do
  begin
    Field := @PJamBuffer(mheader)^.Subfields[Index];
    S[0] := Chr(Field^.DataLen);
    Move(PJamBuffer(mheader)^.Subfields[Index + 8], S[1], Field^.DataLen);
    Inc(Index, Field^.DataLen + 8);
    case Field^.FieldID of
      4: sprint('MSGID: ' + S);
      5: sprint('REPLY: ' + S);
      7: sprint('PID: ' + S);
      8: sprint('VIA ' + S);
      2000: sprint(S);
      2001: sprint('SEEN-BY ' + S);
      2002: sprint('PATH ' + S);
      2003: sprint('FLAGS ' + S);
      2004: sprint('TZUTC: ' + S);
    end;
  end;
end;

{ Extract the message date. }
function msgdate(P: Pointer): String;
begin
  msgdate := etime(PMsgHdrRec(P)^.Date);
end;

{ Read the sender address. }
function fromaddr(P: PJamBuffer): String;
var
  S: String;
  Zone, Net, Node, Point: Word;  { Zone, net, node and point for fromaddr }
begin
  S := getsubfield(0, P);
  if S = '' then
  begin
    S := getsubfield(4, P);
    if parseaddr(S, Zone, Net, Node, Point) then
      S := addrstr(Zone, Net, Node, Point)
    else S := '';
  end;
  fromaddr := S;
end;

{ Read the destination address. }
function toaddr(P: PJamBuffer): String;
var
  S: String;
  Zone, Net, Node, Point: Word;  { Zone, net, node and point for toaddr }
begin
  S := getsubfield(1, P);
  if S = '' then
  begin
    S := getsubfield(5, P);
    if parseaddr(S, Zone, Net, Node, Point) then
      S := addrstr(Zone, Net, Node, Point)
    else S := '';
  end;
  toaddr := S;
end;

{ Extract the sender from the message. }
function msgfrom(P: Pointer; B: Boolean): String;
var
  S: String;
begin
  S := getsubfield(2, P);
  if B then S := S + ' @' + fromaddr(P);
  msgfrom := S;
end;

{ Extract the recipient from the message. }
function msgto(P: Pointer; B: Boolean): String;
var
  S: String;
begin
  if (not (mbinternet in CurrentMsgArea.MStatus)) or (getsubfield(3, P) <> '') then
  begin
    S := getsubfield(3, P);
    if B then S := S + ' @' + toaddr(P);
  end
  else S := 'All';
  msgto := S;
end;

{ Extract the message subject. }
function msgsubj(P: Pointer): String;
begin
  msgsubj := getsubfield(6, P);
end;

{ Show attach and update Line. }
procedure showattach(P: PJamBuffer; List: Boolean; Width: Integer);
var
  S, Line: String;  { S and line for showattach }
  Field: PJamSubfield;  { Field for showattach }
  ID, Count, Index: Word;  { ID, count and index for showattach }
begin
  if jfileattach in P^.Header.Attribute then
  begin
    Line := '';
    Index := 1;
    Count := 0;
    while Index < P^.Header.SubfieldLen do
    begin
      Field := @P^.Subfields[Index];
      ID := Field^.FieldID;
      if ID = 9 then
      begin
        S[0] := Chr(Field^.DataLen);
        Move(P^.Subfields[Index + 8], S[1], Field^.DataLen);
        if not so then S := stripname(S);
        Inc(Count);
        if List then sprint(cstrl(Count) + ': ' + S)
        else Line := Line + S + ' ';
      end;
      Inc(Index, Field^.DataLen + 8);
    end;
    setparam(8, Line);
    if Width > 0 then lprintn(Width)
    else
    begin
      sprint(replicate(' ', Abs(Width)) + Line);
      if jkillfiles in P^.Header.Attribute then lprintn(1296);
    end;
  end;
end;

{ Identify the subject prefix. }
function subjprefix(S: String; B: Boolean): String;
begin
  subjprefix := aonoff(B, LangStr(1027), LangStr(1028)) + S;
end;

{ Update Attr and Value during msgattrs. }
function msgattrs(P: PJamBuffer): String;
var
  S, Value: String;  { S and value for msgattrs }
  Attr: JamMsgAttr;
begin
  S := '';
  for Attr := jlocal to jdeleted do
    if Attr in P^.Header.Attribute then
    begin
      Value := LangStr(1000 + jamattr[ShortInt(Attr)]);
      if Value <> '' then S := S + Value + ' ';
    end;
  msgattrs := S;
end;

{ Update abort and IsSender during outmessagetext. }
function outmessagetext(P: PJamBuffer; Reserved, Exporting, Clear, KeepCount: Boolean): Boolean;
var
  S: String;
  IsSender, Deleted: Boolean;  { Is sender and deleted flag for outmessagetext }

  { Export line using clearparams. }
  procedure ExportLine(Line: String);
  var
    Error: Integer;  { Error status }
  begin
    if not Exporting then Exit;
    if stripcols then Line := StripColor(Line);
    Writeln(expfile, Line);
    Error := IOResult;
    if Error > 0 then
    begin
      clearparams;
      setparam(1, expname);
      lprintn(1395);
      Exporting := False;
      abort := True;
    end;
  end;

  { Print body and update abort. }
  procedure PrintBody;
  var
    Index: LongInt;
    Carry: String;  { Carry for PrintBody }
    SavedPause: Byte;  { Saved pause for PrintBody }
    HasEsc, ReservedFlag, EndedWithCR, LastWasBlank, Done: Boolean;  { Has esc, reserved flag, ended with carriage-return, last was blank and done flag for PrintBody }

    { Display line and update Color. }
    procedure DisplayLine(Line: String);
    var
      Color: Integer;  { Color for DisplayLine }
      Unused: Byte;
      Quoted: Boolean;  { Quoted from isquote }
    begin
      Color := -1;
      if Copy(Line, 1, 3) = '`#(' then Quoted := False
      else Quoted := isquote(Line);
      if Line = '' then LastWasBlank := True
      else LastWasBlank := False;
      if Exporting then
      begin
        if Line[1] = #1 then Line[1] := '@'
        else if istear(Line) or isorigin(Line) then Line[2] := '!'
        else if Copy(Line, 1, 9) = 'SEEN-BY: ' then Line[1] := '$';
        ExportLine(Line);
      end
      else
      begin
        Color := -1;
        if istear(Line) then Color := CurrentMsgArea.Tear_Color
        else if isorigin(Line) then Color := CurrentMsgArea.Origin_Color
        else if Quoted then Color := CurrentMsgArea.Quote_Color
        else if iskludge(Line) then
        begin
          if not showkludge then Exit;
          if Line[1] = #1 then Line[1] := '#';
          Color := CurrentMsgArea.Origin_Color;
        end;
        if Color <> -1 then SetC(Color);
        print(Line);
        if Color <> -1 then SetC(CurrentMsgArea.Text_Color);
        if not KeepCount then lil := 0;
      end;
    end;

    { Read a line of text. }
    function ReadLine(var Posn: LongInt): String;
    var
      TabColumn, SplitAt: Integer;  { Tab column and split at for ReadLine }
      Ch: Char;
      Line: String;  { Line from rtrim }
      DoneLine: Boolean;  { Done line flag for ReadLine }
    begin
      Ch := #0;
      Line := Carry;
      Carry := '';
      DoneLine := False;
      if ((Length(Line) > 0) and EndedWithCR) or (ThisUser.LineLen <= lenn(Line)) then
        DoneLine := True
      else EndedWithCR := False;
      while not DoneLine do
      begin
        Ch := msgbuf^[Posn];
        Inc(Posn);
        case Ch of
          #10: ;
          #13: ;
          #141: ;
          else case Ch of
            #9:
              if not HasEsc then
              begin
                TabColumn := lenn(Line);
                repeat
                  Line := Line + ' ';
                  Inc(TabColumn);
                until (TabColumn mod 8) = 0;
              end;
            #27:
              begin
                Line := Line + Ch;
                HasEsc := True;
              end;
            else Line := Line + Ch;
          end;
        end;
        if (Length(Line) = 255) or (Posn > 65535) or (Posn > msglen) or (Ch = #13) then
          DoneLine := True;
      end;
      if Ch = #13 then EndedWithCR := True;
      if (not HasEsc) and (not iskludge(Line)) then
      begin
        if (Length(Line) > 0) and (Line[1] = #2) then
          Line := '`#(' + Copy(Line, 2, 255);
        if ThisUser.LineLen <= lenn(Line) then
        begin
          SplitAt := 1;
          while ThisUser.LineLen > SplitAt do Inc(SplitAt);
          if Pos(' ', Copy(Line, 1, SplitAt)) > 0 then
            while (Line[SplitAt] <> ' ') and (SplitAt > 0) do Dec(SplitAt);
          Carry := Copy(Line, SplitAt + 1, 255);
          Line := rtrim(Copy(Line, 1, SplitAt));
        end;
      end;
      ReadLine := Line;
    end;

  begin
    abort := False;
    SavedPause := pausemode;
    HasEsc := False;
    pausemode := 3;
    if not (mbansi in CurrentMsgArea.MStatus) then
      for Index := 1 to msglen div 2 do
        if msgbuf^[Index] = #27 then
        begin
          pausemode := 0;
          Break;
        end;
    Done := False;
    LastWasBlank := False;
    Index := 1;
    Carry := '';
    SetC(CurrentMsgArea.Text_Color);
    while (not Done) and (not HangUp) do
      if ((Index > msglen) or abort) or (Index > 65535) then Done := True
      else
      begin
        DisplayLine(ReadLine(Index));
        if EndedWithCR then
          while (Carry <> '') and (not abort) and (not HangUp) do DisplayLine(ReadLine(Index));
      end;
    if Carry <> '' then DisplayLine(Carry);
    if not LastWasBlank then DisplayLine('');
    pausemode := SavedPause;
  end;

begin
  tleft;
  abort := False;
  IsSender := fromyou;
  Deleted := jdeleted in P^.Header.Attribute;
  if Deleted then
    if (not IsSender) and (not aacs(CurrentMsgArea.SysOpACS)) then
    begin
      outmessagetext := False;
      Exit;
    end;
  lil := 0;
  if Clear then cls
  else print('');
  clearparams;
  setparam(1, subjprefix(msgfrom(P, CurrentMsgArea.mbtype = 2), fromyou));
  setparam(2, subjprefix(msgto(P, CurrentMsgArea.mbtype = 2), toyou));
  setparam(3, msgsubj(P));
  S := '';
  if P^.Header.ReplyTo > 0 then S := S + cstrl(P^.Header.ReplyTo) + ' <';
  if (P^.Header.ReplyTo > 0) or (P^.Header.Reply1st > 0) then S := S + '-'
  else S := LangStr(1026);
  if P^.Header.Reply1st > 0 then S := S + '> ' + cstrl(P^.Header.Reply1st);
  setparam(4, S);
  setparam(5, msgattrs(P));
  setparam(6, msgdate(P));
  if Deleted then setparam(7, LangStr(1025));
  S := LangStr(1030);
  lprintacr(S);
  S := LangStr(1031);
  lprintacr(S);
  S := LangStr(1032);
  lprintacr(S);
  S := LangStr(1033);
  lprintacr(S);
  S := msgsubj(P);
  if S <> '' then
  begin
    S := LangStr(1036);
    lprintacr(S);
  end;
  showattach(P, False, 1037);
  S := LangStr(1039);
  lprintacr(S);
  if msglen > 65535 then
  begin
    S := LangStr(1072);
    lprintacr(S);
    ExportLine(mci(S));
  end;
  if showkludge and (not abort) then showkludges;
  if not abort then PrintBody;
  outmessagetext := True;
end;

end.
