unit Sysop21;

{ SysOp prompts and security-range editors. The range editors descend from
  the Telegard 2.5 SYSOP21 GetSecRange routine. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common, Common3;

procedure pausemsg(S: String);
procedure sysophead(S: String);
procedure getselection(var Key: Char; Choices: String);
function qstr(Value: String): String;
procedure getsecrange(Editing: String; var Sec: IntRange);
procedure getbyterange(Editing: String; var Sec: ByteRange);
procedure printopt(Option, Text: String);
procedure printopt2(Width: Byte; Caption, Value, Caption2, Value2: String);
function ayn(Value: Byte): String;
procedure cycleayn(var Value: Byte);
procedure pickvalue(Prompt: String; var Value: LongInt);

implementation
uses MAILREAD;


{ Print opt. }
procedure printopt(Option, Text: String);
begin
  sprint('`07' + Option + '`0B' + Text);
end;

{ Call pausescr from pausemsg. }
procedure pausemsg(S: String);
begin
  if S <> '' then lprint('~SM' + S);
  pausescr;
end;

{ Update Value during cycleayn. }
procedure cycleayn(var Value: Byte);
begin
  Inc(Value);
  if Value > 2 then Value := 0;
end;

{ Format the three-way Ask, Yes or No setting. }
function ayn(Value: Byte): String;
begin
  case Value of
    0: ayn := 'Ask';
    1: ayn := 'Yes';
    2: ayn := 'No';
  end;
end;

{ Update Caption during printopt2. }
procedure printopt2(Width: Byte; Caption, Value, Caption2, Value2: String);
begin
  if Caption2 <> '' then
    Caption := mln(Caption + '`0B' + Value, Width)
  else
    Caption := Caption + '`0B' + Value;
  sprompt('`07' + Caption);
  if Caption2 <> '' then
    sprompt('`07' + Caption2 + '`0B' + Value2);
  nl;
end;

{ Retrieve secrange and update abort. }
procedure getsecrange(Editing: String; var Sec: IntRange);
var
  Page: Byte;  { Page for getsecrange }
  Key: Char;  { Key for getsecrange }
  First, Last, I: Byte;  { First, last and i for getsecrange }
  Value: Integer;  { Value for getsecrange }

  { Show range and update abort. }
  procedure ShowRange(Start: Byte);
  var
    Line: String;  { Line for ShowRange }
    Row, Column: Byte;  { Row and column for ShowRange }
    Index: Integer;  { Index into Sec }
  begin
    abort := False;
    Row := 0;
    repeat
      Line := '`07';
      for Column := 0 to 7 do
      begin
        Index := Start + Row + Column * 20;
        if Index <= 255 then
        begin
          Line := Line + mn(Index, 3) + ':`0B' + mn(Sec[Index], 5);
          if Column <> 7 then Line := Line + '`07 ';
        end;
      end;
      print(Line);
      Inc(Row);
    until (Row > 19) or abort;
  end;

begin
  abort := False;
  Page := 0;
  repeat
    sysophead('Editing: ' + Editing);
    ShowRange(Page);
    nl;
    lprompt('`09Range settings (S)et (T)oggle view (Q)uit : `0B');
    onek(Key, 'QST'^M);
    case Key of
      'S':
        begin
          nl;
          if iniq('`09Range starting value (0-255): `0B', First, 0, 255) then
            if iniq('`09Range ending value (0-255): `0B', Last, 0, 255) then
              if Last >= First then
              begin
                nl;
                Value := Sec[First];
                inw('`09Enter value for range (0-32000): `0B', Value, 0, 32000);
                for I := First to Last do Sec[I] := Value;
              end;
        end;
      'T': if Page = 0 then Page := 160 else Page := 0;
    end;
  until (Key = 'Q') or HangUp;
end;

{ Retrieve byterange and update abort. }
procedure getbyterange(Editing: String; var Sec: ByteRange);
var
  Page: Byte;  { Page for getbyterange }
  Key: Char;  { Key for getbyterange }
  First, Last, I, Value: Byte;  { First, last, i and value for getbyterange }

  { Show range and update abort. }
  procedure ShowRange(Start: Byte);
  var
    Line: String;  { Line for ShowRange }
    Row, Column: Byte;  { Row and column for ShowRange }
    Index: Integer;  { Index into Sec }
  begin
    abort := False;
    Row := 0;
    repeat
      Line := '`07';
      for Column := 0 to 7 do
      begin
        Index := Start + Row + Column * 20;
        if Index <= 255 then
        begin
          Line := Line + mn(Index, 3) + ':`0B' + mn(Sec[Index], 5);
          if Column <> 7 then Line := Line + '`07 ';
        end;
      end;
      print(Line);
      Inc(Row);
    until (Row > 19) or abort;
  end;

begin
  abort := False;
  Page := 0;
  repeat
    sysophead('Editing: ' + Editing);
    ShowRange(Page);
    nl;
    lprompt('`09Range settings (S)et (T)oggle view (Q)uit : `0B');
    onek(Key, 'QST'^M);
    case Key of
      'S':
        begin
          nl;
          if iniq('`09Range starting value (0-255): `0B', First, 0, 255) then
            if iniq('`09Range ending value (0-255): `0B', Last, 0, 255) then
              if Last >= First then
              begin
                nl;
                Value := Sec[First];
                ini('`09Enter value for range (0-255): `0B', Value, 0, 255);
                for I := First to Last do Sec[I] := Value;
              end;
        end;
      'T': if Page = 0 then Page := 160 else Page := 0;
    end;
  until (Key = 'Q') or HangUp;
end;

{ Evaluate qstr using Value. }
function qstr(Value: String): String;
begin
  qstr := '`07"`0B' + Value + '`07"';
end;

{ Display text for sysophead. }
procedure sysophead(S: String);
begin
  cls;
  nl;
  sprint('`0E' + S);
  nl;
end;

{ Retrieve selection using lprompt. }
procedure getselection(var Key: Char; Choices: String);
begin
  nl;
  lprompt('`09Enter selection or (Q)uit : `0B');
  onek(Key, Choices);
  nl;
end;

{ Update Choices and Value during pickvalue. }
procedure pickvalue(Prompt: String; var Value: LongInt);
var
  I, Count: Integer;  { I and count for pickvalue }
  Choices: String[30];  { Choices for pickvalue }
  Key: Char;  { Key for pickvalue }
begin
  nl;
  Choices := '';
  Count := 0;
  setc(7);
  for I := 1 to 25 do
  begin
    if SysopValues[I] > -1 then
    begin
      sprompt(Chr(I + 64) + ':' + mn(SysopValues[I], 8));
      Inc(Count);
      if Count mod 7 = 0 then nl;
      Choices := Choices + Chr(I + 64);
    end;
    if (I = 25) and (Count mod 7 <> 0) then nl;
  end;
  nl;
  lprompt('`09' + Prompt + ' (' + Copy(Choices, 1, 1) + '-' +
    Copy(Choices, Length(Choices), 1) + '): `0B');
  onek(Key, Choices + ^M);
  case Key of
    'A'..'Z': Value := SysopValues[Ord(Key) - 64];
  end;
end;

end.
