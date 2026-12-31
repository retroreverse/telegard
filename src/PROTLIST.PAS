unit ProtList;

{ Overlay 51: PROTOCOL.DAT record access and the protocol selection list
  (PROTUL/PROTDL display files). }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

procedure LoadProtocol(c: Char);
procedure SaveProtocol(c: Char);
procedure ShowProtocols(ul, sel: Boolean; var keys: String);

implementation
uses BASECODE;


{ Load protocol using OpenFile. }
procedure LoadProtocol(c: Char);
var
  i: Byte;
begin
  OpenFile(ProtFile, 64, SizeOf(ProtRec));
  i := Pos(c, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ');
  if i > 0 then i := i - 1;
  Seek(ProtFile, i);
  Read(ProtFile, Protocol);
  Close(ProtFile);
end;

{ Save protocol using OpenFile. }
procedure SaveProtocol(c: Char);
var
  i: Byte;
begin
  OpenFile(ProtFile, 65, SizeOf(ProtRec));
  i := Pos(c, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ');
  if i > 0 then i := i - 1;
  Seek(ProtFile, i);
  Write(ProtFile, Protocol);
  Close(ProtFile);
end;

{ Show protocols and update PrintfOk. }
procedure ShowProtocols(ul, sel: Boolean; var keys: String);
var
  c: Char;
  n: Byte;
  anybatch, shown: Boolean;  { Anybatch and shown flag for ShowProtocols }
begin
  nl;
  PrintfOk := True;
  if ul then
    printf('PROTUL')
  else
    printf('PROTDL');
  shown := PrintfOk;
  if sel then
  begin
    if shown then
      lprompt(mln(LangStr(264), 37));
    n := 1;
    keys := '!';
  end
  else
  begin
    n := 0;
    keys := '';
  end;
  for c := 'A' to 'Z' do
  begin
    LoadProtocol(c);
    clearparams;
    if aacs(Protocol.acs) and (Protocol.desc <> '') and Protocol.active then
    begin
      if shown then
      begin
        setparam(1, c);
        setparam(2, aonoff(Protocol.batch, '*', ''));
        setparam(3, Protocol.desc);
        lpromptn(267);
        if Protocol.batch then anybatch := True;
        Inc(n);
        if not Odd(n) then nl;
      end;
      keys := keys + c;
    end;
  end;
  if shown then
  begin
    if Odd(n) then nl;
    nl;
    if anybatch then lprintn(265);
  end;
end;

end.
