unit MsgCtrl;

{ Message text buffer, control lines, and FTN address formatting. }
{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common, TimeJunk;

var
  mheader: PMsgHdrRec; { current message header }
  msgptr: Pointer;
  SquishDataFile, SquishIndexFile: File;
  SquishLastReadFile: file of LongInt;
  SquishIndex: SqIndexRec;
  SquishBase: SqBaseRec;
  SquishFrame: SqHdrRec;
  SquishMessage: SqXMsgRec;
  MsgScanFlags: MsgScanRec;
  MsgScanReserve: LongInt;
  fwdarea: Integer;
  fwdnum: Integer;
  MailRecipient: UserRec;
  MailRecipientPad: Word;
  NodelistEntry: NodeIndexRec;
  NodelistRecord: TGNodeDataRec;
  NodelistZone: Word;
  expfile: Text;
  stripcols: Boolean;
  exphdr: Boolean; { Include message headers in the extraction. }
  ExportReserve: Boolean;
  chargenet: Boolean; { Apply the node cost to the current netmail post. }
  expname: String[40];
  PostingAKA: Byte;
  edstat: Byte;
  tostat: Byte;
  substat: Byte;

type
  PJamSubfield = ^JamSubfieldRec;
  JamBuffer = record
    Header: JamHdrRec;
    Subfields: array[1..8192] of Char;
  end;
  PJamBuffer = ^JamBuffer;

function iskludge(S: String): Boolean;
function isquote(S: String): Boolean;
function istear(S: String): Boolean;
function isorigin(S: String): Boolean;
procedure addtext(S: String);
procedure inserttext(Index: Word; S: String);
procedure deletetext(Index, Count: Word);
procedure delsubfield(ID: Word; Header: PJamBuffer);
function getsubfield(ID: Word; Header: PJamBuffer): String;
procedure addsubfield(ID: Word; S: String; Header: PJamBuffer);
procedure setsubfield(ID: Word; S: String; Header: PJamBuffer);
function getkludge(ID: Word; Prefix: String; Header: PJamBuffer): String;
procedure setkludge(ID: Word; Prefix, S: String; Header: PJamBuffer);
procedure parsekludge(S: String; Header: PJamBuffer);
function dos2unix(TimeWord, DateWord: Word): LongInt;
procedure unix2dos(Stamp: LongInt; var PackedStamp: BitmapDate);
function asciiz2str(var Buffer; Len: Byte): String;
procedure str2asciiz(S: String; var Buffer; Len: Byte);
function addrstr(Zone, Net, Node, Point: Word): String;
function parseaddr(S: String; var Zone, Net, Node, Point: Word): Boolean;
procedure bmsetup(S: String);
function bmsearch(S: String; Start, Limit: Word): Word;
procedure writescanlog(S: astr; Msg: LongInt);

implementation
uses LOGON2;


function dos2unix(TimeWord, DateWord: Word): LongInt;
var
  Stamp: DateTimeRec;
begin
  Stamp.Day := DateWord and $1F;
  Stamp.Month := (DateWord and $1FF) shr 5;
  Stamp.Year := (DateWord shr 9) + 1980;
  Stamp.Hour := TimeWord shr 11;
  Stamp.Min := (TimeWord and $7FF) shr 5;
  Stamp.Sec := (TimeWord and $1F) shl 1;
  dos2unix := dt2unix(Stamp);
end;

procedure unix2dos(Stamp: LongInt; var PackedStamp: BitmapDate);
var
  DT: DateTimeRec;
begin
  unix2dt(Stamp, DT);
  PackedStamp.Date := ((DT.Month shl 5) or DT.Day) or ((DT.Year - 1980) shl 9);
  PackedStamp.Time := (DT.Hour shl 11) or (DT.Min shl 5) or (DT.Sec shr 1);
end;

function asciiz2str(var Buffer; Len: Byte): String;
var
  P: ^Char;
  S: String;
  I: Byte;
begin
  S := '';
  I := 1;
  P := @Buffer;
  while (I <= Len) and (P^ > #0) do
  begin
    S := S + P^;
    Inc(I);
    Inc(P);
  end;
  asciiz2str := S;
end;

procedure str2asciiz(S: String; var Buffer; Len: Byte);
var
  I: Integer;
  Count: Byte;
  Bytes: array[1..255] of Char absolute Buffer;
begin
  FillChar(Buffer, Len, 0);
  if Length(S) < Len then Count := Length(S)
  else Count := Len - 1;
  for I := 1 to Count do Bytes[I] := S[I];
end;

function getsubfield(ID: Word; Header: PJamBuffer): String;
var
  S: String;
  Field: PJamSubfield;
  Found, Index: Word;
begin
  S := '';
  Index := 1;
  Found := $FFFF;
  while (Index < Header^.Header.SubfieldLen) and (Index <= $2000) and (Found <> ID) do
  begin
    Field := @Header^.Subfields[Index];
    if (Field^.FieldID = ID) and (Field^.DataLen < 100) then
    begin
      Found := ID;
      S[0] := Chr(Field^.DataLen);
      Move(Header^.Subfields[Index + 8], S[1], Field^.DataLen);
    end;
    Inc(Index, Field^.DataLen + 8);
  end;
  getsubfield := S;
end;

function getkludge(ID: Word; Prefix: String; Header: PJamBuffer): String;
var
  S: String;
  Field: PJamSubfield;
  Found, Index: Word;
begin
  S := '';
  Index := 1;
  Found := $FFFF;
  while (Index < Header^.Header.SubfieldLen) and (Index <= $2000) and (Found <> ID) do
  begin
    Field := @Header^.Subfields[Index];
    if Field^.FieldID = ID then
    begin
      S[0] := Chr(Field^.DataLen);
      Move(Header^.Subfields[Index + 8], S[1], Field^.DataLen);
      if Pos(Prefix, S) = 1 then Found := ID
      else S := '';
    end;
    Inc(Index, Field^.DataLen + 8);
  end;
  getkludge := S;
end;

procedure addsubfield(ID: Word; S: String; Header: PJamBuffer);
var
  Field: PJamSubfield;
  Index: Word;
begin
  if (S <> '') and ((Header^.Header.SubfieldLen + 8 + Length(S)) < $2000) then
  begin
    Index := Header^.Header.SubfieldLen + 1;
    Field := @Header^.Subfields[Index];
    Field^.FieldID := ID;
    Field^.Reserved1 := 0;
    Field^.DataLen := Length(S);
    Move(S[1], Header^.Subfields[Index + 8], Field^.DataLen);
    Inc(Header^.Header.SubfieldLen, Field^.DataLen + 8);
  end;
end;

procedure delsubfield(ID: Word; Header: PJamBuffer);
var
  Field: PJamSubfield;
  Found, Index: Word;
  FieldSize: LongInt;
begin
  Index := 1;
  Found := $FFFF;
  while (Index < Header^.Header.SubfieldLen) and (Index < $2000) and (Found <> ID) do
  begin
    Field := @Header^.Subfields[Index];
    if Field^.FieldID = ID then
    begin
      FieldSize := Field^.DataLen + 8;
      Move(Header^.Subfields[Index + 8 + Field^.DataLen], Header^.Subfields[Index],
        $1FA0 - Index - 8 - Field^.DataLen);
      Dec(Header^.Header.SubfieldLen, FieldSize);
      Found := ID;
    end
    else Inc(Index, Field^.DataLen + 8);
  end;
end;

procedure setsubfield(ID: Word; S: String; Header: PJamBuffer);
begin
  delsubfield(ID, Header);
  addsubfield(ID, S, Header);
end;

procedure setkludge(ID: Word; Prefix, S: String; Header: PJamBuffer);
var
  Field: PJamSubfield;
  Found, Index: Word;
  FieldSize: LongInt;
  Value: String;
begin
  Index := 1;
  Found := $FFFF;
  while (Index < Header^.Header.SubfieldLen) and (Index < $2000) and (Found <> ID) do
  begin
    Field := @Header^.Subfields[Index];
    if Field^.FieldID = ID then
    begin
      Value[0] := Chr(Field^.DataLen);
      Move(Header^.Subfields[Index + 8], Value[1], Field^.DataLen);
      if Pos(Prefix, Value) = 1 then
      begin
        FieldSize := Field^.DataLen + 8;
        Move(Header^.Subfields[Index + FieldSize], Header^.Subfields[Index], $1FA0 - Index - FieldSize);
        Dec(Header^.Header.SubfieldLen, FieldSize);
        Found := ID;
      end;
    end
    else Inc(Index, Field^.DataLen + 8);
  end;
  if S <> '' then
  begin
    Index := Header^.Header.SubfieldLen + 1;
    Field := @Header^.Subfields[Index];
    Field^.FieldID := ID;
    Field^.Reserved1 := 0;
    Field^.DataLen := Length(S);
    Move(S[1], Header^.Subfields[Index + 8], Field^.DataLen);
    Inc(Header^.Header.SubfieldLen, Field^.DataLen + 8);
  end;
end;

procedure parsekludge(S: String; Header: PJamBuffer);
begin
  if Copy(S, 1, 7) = #1'MSGID:' then addsubfield(4, Copy(S, 9, 255), Header)
  else if Copy(S, 1, 7) = #1'REPLY:' then addsubfield(5, Copy(S, 9, 255), Header)
  else if Copy(S, 1, 5) = #1'PID:' then addsubfield(7, Copy(S, 7, 255), Header)
  else if Copy(S, 1, 4) = #1'VIA' then addsubfield(9, Copy(S, 6, 255), Header)
  else if Copy(S, 1, 6) = #1'FLAGS' then addsubfield(2003, Copy(S, 8, 255), Header)
  else if Copy(S, 1, 7) = #1'TZUTC:' then addsubfield(2004, Copy(S, 9, 255), Header)
  else if Copy(S, 1, 5) = 'PATH:' then addsubfield(2002, Copy(S, 7, 255), Header)
  else if Copy(S, 1, 8) = 'SEEN-BY:' then addsubfield(2001, Copy(S, 10, 255), Header)
  else addsubfield(2000, Copy(S, 2, 255), Header);
end;

procedure addtext(S: String);
begin
  if Length(S) + msglen > 65535 then Delete(S, (0 - msglen) + 65535, Length(S));
  Move(S[1], msgbuf^[msglen + 1], Length(S));
  msglen := Length(S) + msglen;
end;

procedure inserttext(Index: Word; S: String);
begin
  if Length(S) + msglen >= 65535 then msglen := 65535 - Length(S);
  Move(msgbuf^[Index], msgbuf^[Length(S) + Index], msglen - Index + 1);
  Move(S[1], msgbuf^[Index], Length(S));
  msglen := Length(S) + msglen;
end;

procedure deletetext(Index, Count: Word);
var
  I: Word; { Original local slot. }
begin
  Move(msgbuf^[Index + Count], msgbuf^[Index], (msglen - Count) - Index + 1);
  msglen := msglen - Count;
end;

function iskludge(S: String): Boolean;
begin
  if Length(S) > 0 then
    iskludge := (Copy(S, 1, 9) = 'SEEN-BY: ') or (S[1] = #1)
  else iskludge := False;
end;

function isquote(S: String): Boolean;
var
  I: Integer;
begin
  I := Pos('>', S);
  isquote := (I > 0) and (I <= 5);
end;

function istear(S: String): Boolean;
begin
  if Length(S) > 0 then
    istear := (S = '---') or (Copy(S, 1, 4) = '--- ')
  else istear := False;
end;

function isorigin(S: String): Boolean;
begin
  if Length(S) > 0 then
    isorigin := (Pos(' * Origin:', S) = 1) or (Pos(' # Origin:', S) = 1)
  else isorigin := False;
end;

function addrstr(Zone, Net, Node, Point: Word): String;
begin
  addrstr := cstrl(Zone) + ':' + cstrl(Net) + '/' +
    cstrl(Node) + aonoff(Point = 0, '', '.' + cstrl(Point));
end;

function parseaddr(S: String; var Zone, Net, Node, Point: Word): Boolean;
var
  Count, TokenPos, Index: Integer; { TokenPos preserves the original frame. }
  Digits: String[5];
  N: Word;
  HasPoint, Done: Boolean;
begin
  Zone := 0;
  Net := 0;
  Node := 0;
  Point := 0;
  if S = '' then
  begin
    parseaddr := False;
    Exit;
  end
  else S := S + #13;
  if Pos('@', S) > 0 then Delete(S, Pos('@', S), Length(S));
  S := trim(S);
  HasPoint := False;
  Done := False;
  Index := 1;
  while not Done do
  begin
    Count := 1;
    Digits := '';
    while (Count <= 5) and isdigit(S[Index]) do
    begin
      Digits := Digits + S[Index];
      Inc(Index);
    end;
    N := value(Digits);
    case S[Index] of
      ':': Zone := N;
      '/': Net := N;
      '.':
        begin
          Node := N;
          HasPoint := True;
        end;
      else
        begin
          if HasPoint then Point := N
          else
          begin
            Node := N;
            Point := 0;
          end;
          Done := True;
        end;
    end;
    Inc(Index);
  end;
  parseaddr := True;
end;

procedure bmsetup(S: String);
var
  I, Len: Integer;
begin
  Len := Length(S);
  FillChar(skiptab, SizeOf(skiptab), Len + 1);
  for I := 1 to Len do skiptab[S[I]] := Len + 1 - I;
end;

function bmsearch(S: String; Start, Limit: Word): Word;
var
  Index, Len, I: Word;
begin
  Len := Length(S);
  I := 1;
  Index := Start;
  while (I <= Len) and (I + Index <= Limit) do
    if UpCase(msgbuf^[I + Index]) = S[I] then Inc(I)
    else
    begin
      Inc(Index, skiptab[UpCase(msgbuf^[Index + Len + 1])]);
      I := 1;
    end;
  if I > Len then bmsearch := Index + 1
  else bmsearch := 0;
end;

procedure writescanlog(S: astr; Msg: LongInt);
var
  F: Text;
begin
  if Config.WriteScanLog <> '' then
  begin
    Assign(F, Config.WriteScanLog + S);
    Append(F);
    if IOResult = 2 then Rewrite(F);
    Writeln(F, CurrentMsgArea.MsgPath + CurrentMsgArea.FileName, ' ', Msg);
    Close(F);
    InOutRes := 0;
  end;
end;

end.
