unit COMMON3;

{ Overlay unit: only the routines other matched units call are declared so far
  (stubs with caller-verified signatures). }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

const
  NodelistInputHelp: String = '';

procedure inputwn1(var S: String; Initial: String; Count: Integer;
  Allowed: CharSet; A, B: Byte; C, Attr: Boolean);
procedure inputac(var Flags: UFlags);
procedure inputdefault(Prompt: String; var S: String); { $0B4A }
procedure inputar(var Flags: ACRqs);
procedure inputcolor(Prompt: String; var Color: Byte);

procedure ini(Prompt: String; var N: Byte; Lo, Hi: Byte);

function iniq(Prompt: String; var N: Byte; Lo, Hi: Byte): Boolean;
procedure inputdate(Prompt: String; var DateText: String);
procedure inputset(Prompt: String; var S: String; MaxLen: Byte; Allowed: CharSet);

procedure inu(Prompt: String; var N: Integer; Lo, Hi: Integer);
function inuq(Prompt: String; var N: Integer; Lo, Hi: Integer): Boolean;

procedure inl(Prompt: String; var N: LongInt; Lo, Hi: LongInt);

function inlq(Prompt: String; var N: LongInt; Lo, Hi: LongInt): Boolean;

procedure inputpath(Prompt: String; var S: String; MaxLen: Byte; WithSlash: Boolean);

procedure inputphone(Prompt: String; var Phone: String; Mode: Byte);
procedure inputzipcode(Prompt: String; var PostalCode: String; Mode: Byte);
procedure input(Prompt: String; var S: String; MaxLen, Flags, Attr: Byte); { $14EF }
procedure inputmain(Prompt: String; var S: String; Allowed: CharSet; A, B, C, D: Byte); { $1546 }
procedure inputtime(Prompt: String; var Mins: Word);
procedure inputtimerange(Prompt: String; var FromTime, ToTime: Word);
procedure inputdatetime(Prompt: String; var Date: LongInt; A, B: Boolean);
procedure achelp;
procedure inw(Prompt: String; var N: Integer; Lo, Hi: Integer);
function inwq(Prompt: String; var N: Word; Lo, Hi: Word): Boolean;

function inrange(Value, Lo, Hi: LongInt): Boolean;
procedure inputbar(Count: Byte);
procedure inputnum(Prompt: String; var S: String; Lo, Hi: LongInt);

implementation

uses
  FILEUTIL, Crt, BBSUtil, DosFile;

{ Check the value against the supplied bounds. }
function inrange(Value, Lo, Hi: LongInt): Boolean;
begin
  inrange := (Value >= Lo) and (Value <= Hi);
end;

{ Input bar and update Column. }
procedure inputbar(Count: Byte);
var
  I, Column: Integer;  { I and column for inputbar }
begin
  if not (okansi or okavatar) then Exit;
  if Count <= 0 then Exit;
  if wantout then
  begin
    Column := WhereX;
    for I := 1 to Count do Write(' ');
    GotoXY(Column, WhereY);
  end;
  if outcom then
  begin
    for I := 1 to Count do sendcom1(' ');
    if okavatar then pr1(#25#8 + Chr(Count))
    else if okansi then pr1(#27'[' + cstrl(Count) + 'D');
  end;
  Dec(pap, Count);
end;

{ Input number and update Allowed. }
procedure inputnum(Prompt: String; var S: String; Lo, Hi: LongInt);
var
  Allowed: CharSet;  { Allowed for inputnum }
  Count: LongInt;  { Count for inputnum }
begin
  setparam(1, cstrl(Lo));
  setparam(2, cstrl(Hi));
  lprompt(Prompt);
  Count := Length(cstrl(Hi));
  if Length(cstrl(Lo)) > Count then Count := Length(cstrl(Lo));
  inputbar(Count);
  if S <> '' then sprompt(S);
  Allowed := ['0'..'9'];
  if (Lo < 0) or (Hi < 0) then Allowed := Allowed + ['-'];
  inputwn1(S, '', Count, Allowed, 0, 0, False, True);
end;

{ Call inputnum from ini. }
procedure ini(Prompt: String; var N: Byte; Lo, Hi: Byte);
var
  S: String;
begin
  S := cstrl(N);
  inputnum(Prompt, S, Lo, Hi);
  if (value(S) >= Lo) and (value(S) <= Hi) then
    N := value(S);
  nl;
end;

{ Call inputnum from iniq. }
function iniq(Prompt: String; var N: Byte; Lo, Hi: Byte): Boolean;
var
  S: String;
begin
  iniq := False;
  S := '';
  inputnum(Prompt, S, Lo, Hi);
  if ((S <> '') and (value(S) >= Lo)) and (value(S) <= Hi) then
  begin
    N := value(S);
    iniq := True;
  end;
  nl;
end;

{ Call inputnum from inuq. }
function inuq(Prompt: String; var N: Integer; Lo, Hi: Integer): Boolean;
var
  S: String;
begin
  inuq := False;
  S := '';
  inputnum(Prompt, S, Lo, Hi);
  if ((S <> '') and (value(S) >= Lo)) and (value(S) <= Hi) then
  begin
    N := value(S);
    inuq := True;
  end;
  nl;
end;

{ Call inputnum from inw. }
procedure inw(Prompt: String; var N: Integer; Lo, Hi: Integer);
var
  S: String;
begin
  S := cstrl(Word(N));
  inputnum(Prompt, S, Word(Lo), Word(Hi));
  if (value(S) >= Word(Lo)) and (value(S) <= Word(Hi)) then
    N := value(S);
  nl;
end;

{ Call inputnum from inwq. }
function inwq(Prompt: String; var N: Word; Lo, Hi: Word): Boolean;
var
  S: String;
begin
  inwq := False;
  S := '';
  inputnum(Prompt, S, Lo, Hi);
  if ((S <> '') and (value(S) >= Lo)) and (value(S) <= Hi) then
  begin
    N := value(S);
    inwq := True;
  end;
  nl;
end;

{ Call inputnum from inlq. }
function inlq(Prompt: String; var N: LongInt; Lo, Hi: LongInt): Boolean;
var
  S: String;
begin
  inlq := False;
  S := '';
  inputnum(Prompt, S, Lo, Hi);
  if ((S <> '') and (value(S) >= Lo)) and (value(S) <= Hi) then
  begin
    N := value(S);
    inlq := True;
  end;
  nl;
end;

{ Call inputnum from inl. }
procedure inl(Prompt: String; var N: LongInt; Lo, Hi: LongInt);
var
  S: String;
begin
  S := cstrl(N);
  inputnum(Prompt, S, Lo, Hi);
  if (value(S) >= Lo) and (value(S) <= Hi) then
    N := value(S);
  nl;
end;

{ Call inputnum from inu. }
procedure inu(Prompt: String; var N: Integer; Lo, Hi: Integer);
var
  S: String;
begin
  S := cstrl(N);
  inputnum(Prompt, S, Lo, Hi);
  if (value(S) >= Lo) and (value(S) <= Hi) then
    N := value(S);
  nl;
end;

{ Input timerange and update StartTime. }
procedure inputtimerange(Prompt: String; var FromTime, ToTime: Word);
var
  StartTime, EndTime: Word;  { Start time and end time for inputtimerange }
begin
  StartTime := FromTime;
  EndTime := ToTime;
  if pynq(Prompt, False) then
  begin
    nl;
    lprintn($195);
    nl;
    inputtime(LangStr($196), StartTime);
    nl;
    inputtime(LangStr($197), EndTime);
  end
  else
  begin
    StartTime := 0;
    EndTime := 0;
  end;
  nl;
  lprint(LangStr($19A) + timerange(StartTime, EndTime));
  if pynq(LangStr($19B), False) then
  begin
    FromTime := StartTime;
    ToTime := EndTime;
  end;
end;

{ Input time and update Hours. }
procedure inputtime(Prompt: String; var Mins: Word);
var
  Reserved: Word; { Original stack slot. }
  Hours, Minutes: Word;  { Hours and minutes for inputtime }
begin
  Hours := Mins div 60;
  Minutes := Mins mod 60;
  if Prompt <> '' then lprint(Prompt);
  inw(LangStr($198), Integer(Hours), 0, 23);
  inw(LangStr($199), Integer(Minutes), 0, 59);
  Mins := Hours * 60 + Minutes;
end;

{ Input default using lprompt. }
procedure inputdefault(Prompt: String; var S: String);
begin
  lprompt(Prompt);
  inputbar(40);
  sprompt(S);
  inputwn1(S, '', 40, [' '..#127], 0, 0, False, True);
  nl;
end;

{ Input date and update Text. }
procedure inputdate(Prompt: String; var DateText: String);
var
  Reserved: Byte; { Original stack slot. }
  Text: String[10];  { Text from str2ufmt }
begin
  Text := str2ufmt(DateText);
  lprompt(Prompt);
  inputbar(8);
  sprompt(Text);
  inputwn1(Text, '##/##/##', 8, ['0'..'9'], 0, 0, False, True);
  nl;
  if Length(Text) = 8 then
  begin
    Text := ufmt2str(Text);
    if inrange(value(Copy(Text, 1, 2)), 1, 12) then
      if inrange(value(Copy(Text, 4, 2)), 1, 31) then DateText := Text;
  end;
end;

{ Input datetime and update DateText. }
procedure inputdatetime(Prompt: String; var Date: LongInt; A, B: Boolean);
var
  DateText: String;  { Date text from FormatTimeStamp }
  Minutes: Word;  { Minutes for inputdatetime }
  DatePart, TimePart: LongInt;  { Date part and time part for inputdatetime }
begin
  DateText := FormatTimeStamp('%m/%d/%y', Date);
  TimePart := 0;
  DatePart := 0;
  if A then
  begin
    inputdate(Prompt, DateText);
    DatePart := str2unix(DateText);
  end;
  if B then
  begin
    if A then nl;
    Minutes := Date mod 86400 div 60;
    inputtime('', Minutes);
    TimePart := LongInt(Minutes) * 60;
  end;
  Date := DatePart + TimePart;
end;

{ Input phone using lprompt. }
procedure inputphone(Prompt: String; var Phone: String; Mode: Byte);
var
  S: String;
  B: Byte;
begin
  lprompt(Prompt);
  if Mode = 1 then inputbar(12)
  else inputbar(20);
  sprompt(Phone);
  S := Phone;
  if Mode = 1 then
    inputwn1(S, '###-###-####', 12, ['0'..'9'], 0, 0, False, True)
  else
    inputwn1(S, '', 20, ['#', '-', '0'..'9'], 1, 0, False, True);
  nl;
  if Mode = 2 then Phone := S
  else if Length(S) = 12 then Phone := S;
end;

{ Input zipcode and update PostalCode. }
procedure inputzipcode(Prompt: String; var PostalCode: String; Mode: Byte);
var
  S: String;
begin
  lprompt(Prompt);
  if Mode = 2 then inputbar(7)
  else inputbar(10);
  sprompt(PostalCode);
  S := PostalCode;
  if Mode = 1 then
  begin
    inputwn1(S, '#####-####', 10, ['0'..'9'], 0, 0, False, True);
    if (Length(S) = 6) or (Length(S) = 10) then
    begin
      if Length(S) = 6 then Delete(S, 6, 1);
      PostalCode := S;
    end;
  end;
  if Mode = 2 then
  begin
    inputwn1(S, '@#@ #@#', 7, ['0'..'9', 'A'..'Z'], 1, 0, False, True);
    if Length(S) = 7 then PostalCode := S;
  end;
  if Mode = 3 then
  begin
    inputwn1(S, '', 10, [' ', '-', '0'..'9', 'A'..'Z'], 1, 0, False, True);
    PostalCode := S;
  end;
  nl;
end;

{ Input path using lprompt. }
procedure inputpath(Prompt: String; var S: String; MaxLen: Byte; WithSlash: Boolean);
begin
  lprompt(Prompt);
  inputbar(MaxLen);
  sprompt(S);
  inputwn1(S, '', MaxLen,
    ['!', '#'..'&', '('..')', '-'..'.', '0'..':', '@'..'Z', '\', '^'..'_', '{', '}'..'~'], 1, 0, False, True);
  if S <> '' then
    if S[Length(S)] <> '\' then S := S + '\';
  nl;
  if WithSlash then
    if not existdir(S) then
    begin
      nl;
      if pynq(LangStr($19D), True) then
        if not mkpath(S) then
        begin
          lprintn($19E);
          pausescr;
        end;
    end;
end;

{ Input color using clearparams. }
procedure inputcolor(Prompt: String; var Color: Byte);
var
  Saved, Foreground, Background: Byte;  { Saved, foreground and background for inputcolor }
begin
  Saved := Color;
  clearparams;
  setparam(1, colorcode(Color) + colorname(Color));
  if Color > 128 then Color := Color - 128;
  Foreground := Color mod 16;
  Background := Word(Color) div 16;
  lprint(Prompt);
  lprintn($19F);
  if iniq(LangStr($1A0), Foreground, 0, 15) then begin end;
  if iniq(LangStr($1A1), Background, 0, 7) then begin end;
  Color := Foreground + Background * 16;
  if pynq(LangStr($1A2), Saved > 128) then Color := Color + 128;
  if Saved <> Color then
  begin
    setparam(1, colorcode(Color) + colorname(Color));
    if not pynq(LangStr($1A3), True) then Color := Saved;
  end;
end;

{ Call inputmain from input. }
procedure input(Prompt: String; var S: String; MaxLen, Flags, Attr: Byte);
begin
  inputmain(Prompt, S, [' '..#254], 0, MaxLen, Flags, Attr);
end;

{ Input main using lprompt. }
procedure inputmain(Prompt: String; var S: String; Allowed: CharSet; A, B, C, D: Byte);
begin
  lprompt(Prompt);
  if D and 4 <> 4 then inputbar(B);
  sprompt(S);
  inputwn1(S, '', B, Allowed, C, A, D and 2 = 2, D and 1 <> 1);
  nl;
end;

{ Input set using lprompt. }
procedure inputset(Prompt: String; var S: String; MaxLen: Byte; Allowed: CharSet);
begin
  lprompt(Prompt);
  inputbar(MaxLen);
  sprompt(S);
  inputwn1(S, '', MaxLen, Allowed, 1, 0, False, True);
  nl;
end;

{ Call clearparams and setparam from inputar. }
procedure inputar(var Flags: ACRqs);
var
  Key: Char;  { Key for inputar }
begin
  clearparams;
  repeat
    setparam(1, arflags(Flags));
    lpromptn($1A6);
    onek(Key, #13'ABCDEFGHIJKLMNOPQRSTUVWXYZ');
    if isupper(Key) then
      if Key in Flags then Exclude(Flags, Key)
      else Include(Flags, Key);
  until HangUp or (Key = #13);
  nl;
end;

{ Handle achelp using Index and lprintn. }
procedure achelp;
var
  Index: Integer;  { Index for achelp }
begin
  for Index := $1A8 to $1B3 do lprintn(Index);
end;

{ Call clearparams and setparam from inputac. }
procedure inputac(var Flags: UFlags);
var
  Key: Char;  { Key for inputac }
begin
  clearparams;
  repeat
    setparam(1, acflags(Flags));
    lpromptn($1A7);
    onek(Key, #13'?LCFA*ENPKMG12345678');
    if Key = '?' then achelp
    else if Key <> #13 then acch(Key, Flags);
  until HangUp or (Key = #13);
  nl;
end;

{ Update ReplaceDefault and Initial during inputwn1. }
procedure inputwn1(var S: String; Initial: String; Count: Integer;
  Allowed: CharSet; A, B: Byte; C, Attr: Boolean);
type
  ConfigBytes = array[0..SizeOf(ConfigRec)-1] of Byte;
var
  ReplaceDefault, Done: Boolean;  { Replace default and done flag for inputwn1 }
  Text: String;  { Text for inputwn1 }
  First, Second, Key: Char;  { First, second and key for inputwn1 }
  N: Byte;  { Result of lennmci }
  I: Integer;

  { Update NextPosition and Text for inputwn1. }
  procedure Append(Key: Char);
  var
    NextPosition: Integer;  { Index into Initial }

    { Call outchar for Append. }
    procedure Echo(Ch: Char);
    begin
      if B <> 0 then
      begin
        { CONFIG.TG byte at retail DGROUP $5A39 selects local mask echo. }
        if ConfigBytes(Config)[$1467] <> 0 then outchar(Chr(B))
        else
        begin
          if wantout then Write(Ch);
          if outcom then sendcom1(Chr(B));
        end;
      end
      else outchar(Ch);
    end;

  begin
    if Length(Text) < Count then
    begin
      NextPosition := Length(Text) + 1;
      if (Initial[NextPosition] = '?') or
         ((Initial[NextPosition] = '@') and (Key in [' '..'/', ':'..#254])) or
         ((Initial[NextPosition] = '#') and (Key in ['0'..'9'])) then
      begin
        Echo(Key);
        Text := Text + Key;
      end;
      while (Length(Text) < Count) and
            not (Initial[Length(Text) + 1] in ['#', '?', '@']) do
      begin
        Echo(Initial[Length(Text) + 1]);
        Text := Text + Initial[Length(Text) + 1];
      end;
    end;
  end;

  { Move back over the preceding character. }
  procedure Backspace;
  begin
    while (Length(Text) > 0) and not (Initial[Length(Text)] in ['#', '?', '@']) do
    begin
      outchar(#8);
      outchar(' ');
      outchar(#8);
      Delete(Text, Length(Text), 1);
    end;
    if Length(Text) > 0 then
    begin
      outchar(#8);
      outchar(' ');
      outchar(#8);
      Delete(Text, Length(Text), 1);
    end;
  end;

begin
  ReplaceDefault := Attr;
  if C then B := 0;
  if C or (Initial = '') then
    for I := 1 to Count do Initial := Initial + '?';
  Text := S;
  Done := False;
  repeat
    repeat
      getkey(Key);
      case A of
        0: ;
        1: Key := UpCase(Key);
        2: Key := tolower(Key);
        3: if (ReplaceDefault or (Text = '')) or
              ((Length(Text) > 1) and (Text[Length(Text)] = ' ')) then
             Key := UpCase(Key)
           else Key := tolower(Key);
      end;
    until HangUp or (((Key in [#8..#9, #13, #24..#25]) or
          ((Key in ['`', '|']) and C)) or (Key in Allowed));
    if ReplaceDefault and not (Key in [#8, #13, #24..#25, ' ']) then
    begin
      if C then N := lennmci(Text)
      else N := Length(Text);
      for I := 1 to N do
      begin
        outchar(#8);
        outchar(' ');
        outchar(#8);
      end;
      Text := '';
      ReplaceDefault := False;
    end
    else ReplaceDefault := False;
    case Key of
      #25:
        begin
          N := Length(Text);
          while (N > 0) and (Text[N] <> ' ') do Dec(N);
          if C then
            for I := 1 to lennmci(Copy(Text, N, Length(Text))) do
            begin
              outchar(#8);
              outchar(' ');
              outchar(#8);
            end;
          if not C then
            for I := 1 to Length(Copy(Text, N, Length(Text))) do
            begin
              outchar(#8);
              outchar(' ');
              outchar(#8);
            end;
          Text := Copy(Text, 1, N - 1);
        end;
      #24:
        begin
          if C then N := lennmci(Text)
          else N := Length(Text);
          for I := 1 to N do
          begin
            outchar(#8);
            outchar(' ');
            outchar(#8);
          end;
          Text := '';
        end;
      #9:
        begin
          I := Count - Length(Text);
          if I > 5 then I := 5;
          while I > 0 do
          begin
            Append(' ');
            Dec(I);
          end;
        end;
      #8:
        if Length(Text) > 0 then
        begin
          I := 0;
          if C then
          begin
            if (((Length(Text) >= 3) and (Text[Length(Text) - 2] = '`')) and
                 (Text[Length(Text) - 1] in ['0'..'9', 'A'..'F'])) and
                 (Text[Length(Text)] in ['0'..'9', 'A'..'F']) then
              Delete(Text, Length(Text) - 2, 3)
            else if (Length(Text) >= 3) and (Text[Length(Text) - 2] = '|') then
              case Text[Length(Text) - 1] of
                '0'..'2':
                  if Text[Length(Text)] in ['0'..'9'] then Delete(Text, Length(Text) - 2, 3)
                  else I := 1;
                '3':
                  if Text[Length(Text)] in ['0'..'1'] then Delete(Text, Length(Text) - 2, 3)
                  else I := 1;
                else I := 1;
              end
            else I := 1;
          end
          else I := 1;
          if I > 0 then Backspace;
        end;
      '`':
        if C then
        begin
          getkey(First);
          if (Length(Text) + 3 <= Count) and (First in ['0'..'9', 'A'..'F']) then
          begin
            getkey(Second);
            if Second in ['0'..'9', 'A'..'F'] then
            begin
              N := ((Pos(First, '0123456789ABCDEF') - 1) * 16) +
                   (Pos(Second, '0123456789ABCDEF') - 1);
              setc(N);
              Text := Text + '`' + First + Second;
            end
            else
            begin
              Append('`');
              Append(First);
              Append(Second);
            end;
          end
          else
          begin
            Append('`');
            Append(First);
          end;
        end
        else Append('`');
      '|':
        if C then
        begin
          getkey(First);
          if (Length(Text) + 3 <= Count) and (First in ['0'..'3']) then
          begin
            getkey(Second);
            if Second in ['0'..'9'] then
            begin
              N := (Pos(First, '0123456789ABCDEF') - 1) * 10 +
                   (Pos(Second, '0123456789ABCDEF') - 1);
              if N <= 31 then
              begin
                case N of
                  0..15: N := ((Word(curco) div 16) * 16) + N;
                  16..23: N := (curco mod 16) + ((N - 16) * 16);
                  24..31: N := (curco mod 16) + ((N - 24) * 16) + 128;
                end;
                Text := Text + '|' + First + Second;
                setc(N);
              end;
            end
            else
            begin
              Append('|');
              Append(First);
              Append(Second);
            end;
          end
          else
          begin
            Append('|');
            Append(First);
          end;
        end
        else Append('|');
      #13: if Length(Text) > -1 then Done := True;
      else Append(Key);
    end;
  until Done or HangUp;
  if Text = '' then sprompt(NodelistInputHelp);
  NodelistInputHelp := '';
  S := Text;
  setc(7);
end;

end.
