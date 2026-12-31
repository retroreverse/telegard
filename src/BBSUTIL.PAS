unit BBSUtil;

{ Shared text formatting and language-token expansion. }

{$A+,B+,F+,G-,I-,O-,R-,S-,V-}

interface

uses Common;

procedure clearparams;
procedure setparam(Index: Integer; Value: String);
function lennmci(S: String): Integer;
function value(S: String): LongInt;
function cstrl(Value: LongInt): String;
function zeropad(Value, Width: LongInt): String;
function allcaps(S: String): String;
function mln(S: String; Width: Integer): String;
function highlight(S, Search: String): String;

function timerange(StartTime, EndTime: Word): String;

function tolower(C: Char): Char;

function isupper(C: Char): Boolean;
function arflags(var Flags: ACRqs): String;
function acflags(var Flags: UFlags): String;

function colorcode(Color: Byte): String;
function colorname(Color: Byte): String;

function caps(S: String): String;
function isalpha(C: Char): Boolean;

function sqoutsp(S: String): String;

function aonoff(Condition: Boolean; YesText, NoText: String): String;
function FormatNumber(Value: LongInt; Width: Byte): String;

function replicate(S: String; Count: Integer): String;
function mci(S: String): String;

function crc32str(S: String): LongInt;

function ltrim(S: String): String;
function trim(S: String): String;
function extractword(S: String; Index: Byte): String;
function isdigit(C: Char): Boolean;
function mn(L, Width: LongInt): String;
function mnr(L, Width: LongInt): String;
function onoff(Value: Boolean): String;
function centre(S: String; Width: Integer): String;
function stripname(S: String): String;
function mrn(S: String; Width: Integer): String;
function rtrim(S: String): String;
function stripmci(S: String): String;
function substitute(S, Find, Repl: String): String;
function syn(Value: Boolean): String;
function yesno(Value: Boolean): String;
function verline(Mode: Word): String;
function lowcase(S: String): String;
function idstr(Value: LongInt): String;
function hexint(Value: Integer): String;
function hexlong(Value: LongInt): String;

const
  TextParameters: array[1..12] of String[80] = ('','','','','','','','','','','','');
  HexDigits: array[0..15] of Char = '0123456789ABCDEF';

function HexByte(Value: Byte): String;
function ExpandToken(Prefix, Code: Char): String;

implementation

uses
  EVENTS, BaseCode, CRC32, CUser, DosFile, FileQue, FileUtil, MsgCtrl,
  ProtList, TimeJunk, WFCMenu;

type
  THexWord = packed record
    LowByte, HighByte: Byte;  { +0x00 Low byte and high byte in THexWord }
  end;
  THexLong = packed record
    LowWord, HighWord: Integer;  { +0x00 Low word and high word in THexLong }
  end;

{ Clear params. }
procedure clearparams;
var
  I: Integer;
begin
  for I := 1 to 12 do TextParameters[I] := '';
end;

{ Set param. }
procedure setparam(Index: Integer; Value: String);
begin
  TextParameters[Index] := Value;
end;

{ Translate the color selection to a display code. }
function colorcode(Color: Byte): String;
begin
  colorcode := '`' + HexByte(Color);
end;

{ Select a word from the input string. }
function extractword(S: String; Index: Byte): String;
var
  WordText: String;  { Word text for extractword }
  WordIndex, I: Integer;  { Word index and i for extractword }
begin
  while Pos('  ', S) > 0 do Delete(S, Pos('  ', S), 1);
  S := ltrim(S);
  WordText := '';
  WordIndex := 1;
  for I := 1 to Length(S) do
    if WordIndex > Index then Break
    else if S[I] = ' ' then Inc(WordIndex)
    else if Index = WordIndex then WordText := WordText + S[I];
  extractword := WordText;
end;

{ Compute the CRC-32 of the supplied text. }
function crc32str(S: String): LongInt;
var
  CRC: LongInt;  { CRC from UpdateCRC32 }
begin
  CRC := -1;
  CRC := UpdateCRC32(CRC, S[1], Length(S));
  crc32str := CRC;
end;

{ Format a number for display. }
function FormatNumber(Value: LongInt; Width: Byte): String;
var
  Digits, Formatted: String;  { Digits and formatted for FormatNumber }
  Index: Integer;  { Index into Digits }
begin
  Digits := cstrl(Value);
  Formatted := '';
  for Index := Length(Digits) downto 1 do
  begin
    Formatted := Digits[Index] + Formatted;
    if Length(Formatted) mod 4 = 0 then
      Insert(LangChar(97, 1), Formatted, 2);
  end;
  if Width > 0 then
    Formatted := mrn(Formatted, Width);
  FormatNumber := Formatted;
end;

{ Format one byte as hexadecimal. }
function HexByte(Value: Byte): String;
begin
  HexByte := HexDigits[Value shr 4] + HexDigits[Value and $0F];
end;

{ Format the integer as hexadecimal. }
function hexint(Value: Integer): String;
begin
  hexint := HexByte(THexWord(Value).HighByte) + HexByte(THexWord(Value).LowByte);
end;

{ Format a long integer as hexadecimal. }
function hexlong(Value: LongInt): String;
begin
  hexlong := hexint(THexLong(Value).HighWord) + hexint(THexLong(Value).LowWord);
end;

{ Test for an uppercase letter. }
function isupper(C: Char): Boolean;
begin
  isupper := C in ['A'..'Z'];
end;

{ Test for a decimal digit. }
function isdigit(C: Char): Boolean;
begin
  isdigit := C in ['0'..'9'];
end;

{ Test for an alphabetic character. }
function isalpha(C: Char): Boolean;
begin
  isalpha := C in ['A'..'Z', 'a'..'z', #128..#144, #147..#154, #160..#165];
end;

{ Update Blink and Color during colorname. }
function colorname(Color: Byte): String;
var
  Blink: String;  { Blink from LangStr }
  Foreground, Background: Byte;  { Foreground and background for colorname }
begin
  if Color > 128 then
  begin
    Blink := LangStr(37);
    Color := Color - 128;
  end
  else Blink := '';
  Foreground := Color mod 16;
  Background := Word(Color) div 16;
  colorname := LangStr(Foreground + 20) + LangStr(36) + LangStr(Background + 20) + Blink;
end;

{ Update Digits during idstr. }
function idstr(Value: LongInt): String;
var
  Digits: String;  { Digits from RadixStr }
begin
  Digits := RadixStr(Value, 36, 6);
  idstr := Copy(Digits, 1, 2) + '-' + Copy(Digits, 3, 4);
end;

{ Substitute the value associated with a single token. }
function ExpandToken(Prefix, Code: Char): String;
var
  Text: String;  { Text from cstrl }
  Stamp: LongInt;  { Stamp from eventtime }
  I: Integer;
  ReservedFlag, Unknown: Boolean;  { Reserved storage }
begin
  Text := '';
  Unknown := False;
  case Prefix of
    '&':
      if (Code >= '1') and (Code <= '9') then Text := TextParameters[Ord(Code) - Ord('0')]
      else if Code = '0' then Text := TextParameters[10]
      else if Code = 'K' then Text := TextParameters[11]
      else if Code = 'Y' then Text := TextParameters[12]
      else Unknown := True;
    'C':
      case Code of
        'A':
          if spd = 'KB' then Text := '0'
          else if Modem.LockedBaud > 0 then Text := cstrl(Modem.LockedBaud)
          else Text := spd;
        'B':
          if spd = 'KB' then Text := '0'
          else Text := spd;
        'C': Text := mci(Groups[curconf].Name);
        'D': Text := Modem.Desc;
        'E': Text := cstrl(nsl);
        'F': if Config.MultiNode then Text := NodeData.NodePhone;
        'G': Text := curconf;
        'I': Text := cstrl(Modem.IRQ);
        'J': Text := Modem.Address;
        'L':
          if Modem.LockedBaud > 0 then Text := cstrl(Modem.LockedBaud)
          else Text := '0';
        'M': Text := cstrl(nsl div 60);
        'N':
          if Config.MultiNode then Text := cstrl(NodeNumber)
          else Text := LangStr(7);
        'O': Text := COMMON.ctime(COMMON.ltime - timeon);
        'P':
          if spd = 'KB' then Text := '0'
          else Text := cstrl(Modem.ComPort);
        'Q': Text := ChatReasonText;
        'R': Text := cstrl(chatt);
        'S':
          if spd = 'KB' then Text := LangStr(8)
          else Text := spd;
        'T': Text := COMMON.ctime(nsl);
        'U', 'V', 'W', 'X':
          begin
            if (Code = 'U') or (Code = 'V') then I := checkevents('A')
            else I := checkevents('C');
            if I = -1 then Text := LangStr(7)
            else if (Code = 'U') or (Code = 'W') then Text := eventstart(I)
            else Text := eventleft(I);
          end;
        'Y': Text := cstrl((COMMON.ltime - timeon) div 60);
        'Z': Text := stripext(MenuOverridePath);
        else Unknown := True;
      end;
    'D':
      if ChatEcho then
        case Code of
          'A': keepabort := False;
          'D': pausemode := 0;
          'P': pausemode := 1;
          else Unknown := True;
        end
      else Unknown := True;
    'F':
      case Code of
        'B':
          begin
            loadfileboard(CurrentFileAreaNum);
            Text := mci(CurrentFileArea.Desc);
            if fbnoratio in CurrentFileArea.FStatus then Text := Text + LangStr(505);
          end;
        'F': Text := CurrentFileArea.FileName;
        'I': Text := CurrentFileArea.InfoFile;
        'D':
          begin
            loadfileboard(CurrentFileAreaNum);
            Text := cstrl(freek(exdrv(CurrentFileArea.Path)));
          end;
        'L': Text := drivelabel(CurrentFileArea.Path);
        'M':
          if CurrentFileArea.CDLabel = '' then Text := LangStr(7)
          else Text := CurrentFileArea.CDLabel;
        'N': Text := cstrl(cfbase(True, CurrentFileAreaNum));
        'P':
          if (TransferProtocol >= 'A') and (TransferProtocol <= 'Z') then
          begin
            LoadProtocol(TransferProtocol);
            Text := Protocol.Desc;
          end
          else Text := '';
        'Q': Text := cstrl(DownloadCount);
        'S': Text := unix2ufmt(newdate);
        'T': Text := FormatNumber(FileAreaCount, 0);
        'U': Text := FormatNumber(FileAreaBytes, 0);
        else Unknown := True;
      end;
    'M':
      case Code of
        'A':
          with NetworkSettings.NetAddr[CurrentMsgArea.Addr].Addr do Text := addrstr(Zone, Net, Node, Point);
        'B': Text := mci(CurrentMsgArea.Name);
        'F': Text := CurrentMsgArea.FileName;
        'I': Text := CurrentMsgArea.InfoFile;
        'L': Text := cstrl(lomsg);
        'N': Text := cstrl(cmbase(True, board));
        'H': Text := cstrl(himsg);
        'O': Text := cstrl(lastscan);
        'R': Text := cstrl(mlastread);
        else Unknown := True;
      end;
    'O':
      case Code of
        'A': Text := aonoff(ThisUser.QWKArc = '', LangStr(9), ThisUser.QWKArc);
        'B': Text := syn(ThisUser.QWKFromYou);
        'C': Text := syn(ThisUser.QWKBWCtrl);
        'D': Text := syn(ThisUser.QWKNews);
        'E': Text := syn(ThisUser.QWKWelcome);
        'F': Text := syn(ThisUser.QWKGoodbye);
        'G': Text := syn(ThisUser.QWKNewFiles);
        'H': Text := syn(ThisUser.QWKSession);
        'I': Text := syn(ThisUser.QWKPointer);
        'N': Text := Config.QWKPktName;
        else Unknown := True;
      end;
    'R':
      case Code of
        'A': Text := cstrl(Config.TimeBankMax[ThisUser.SL]);
        'B': Text := cstrl(Config.DLKRatio[ThisUser.SL]);
        'C': Text := cstrl(Config.CallAllow[ThisUser.SL]);
        'D': Text := cstrl(Config.DLRatio[ThisUser.SL]);
        'F': Text := cstrl(Config.DailyRatio[ThisUser.SL]);
        'K': Text := cstrl(Config.DailyKRatio[ThisUser.SL]);
        'P': Text := cstrl(Config.TimeDeposit[ThisUser.SL]);
        'R': Text := cstrl(Config.PostRatio[ThisUser.SL]);
        'T': Text := cstrl(Config.TimeAllow[ThisUser.SL]);
        'W': Text := cstrl(Config.TimeWithdraw[ThisUser.SL]);
        else Unknown := True;
      end;
    'S':
      case Code of
        'A': Text := Config.BBSName;
        'B': Text := Config.BBSLocation;
        'C': Text := #12;
        'D': Text := unix2ufmt(COMMON.ltime);
        'E':
          begin
            Stamp := eventtime(nextevent(True));
            Text := unix2ufmt(Stamp) + ' ' + COMMON.ctime(Stamp);
          end;
        'F': Text := Config.BBSPhone;
        'G': Text := #7;
        'H': Text := #8;
        'I': Text := #8' '#8;
        'J': Text := Common.Date;
        'L': Text := FirstMenuCommands;
        'K': Text := #18;
        'M': Text := #13#10;
        'N':
          begin
            if ReadSystemSettings then WriteSystemSettings;
            Text := cstrl(SystemSettings.CallerNum);
          end;
        'O': Text := cstrl(SessionCallerNumber);
        'P': Text := #19;
        'R': Text := #13;
        'S': Text := Config.SysOpName;
        'T': Text := COMMON.ctime(COMMON.ltime);
        'U': Text := OperatingEnvironment + ' ' + DosVersionText;
        'V': Text := BBSVersionText + RegistrationName;
        'W': Text := #23#23#23;
        'X': Text := cstrl((eventtime(nextevent(True)) - COMMON.ltime) div 60);
        'Y': Text := #23;
        else Unknown := True;
      end;
    'T':
      case Code of
        'A': Text := cstrl(ThisUser.PubPost);
        'B': Text := cstrl(ThisUser.PrivPost);
        'C': Text := cstrl(ThisUser.NetPost);
        'D': Text := ratiostr(ThisUser.PubPost, ThisUser.TotalCalls);
        'E': Text := cstrl(ThisUser.Credit);
        'F': Text := cstrl(ThisUser.Debit);
        'G': Text := cstrl(ThisUser.Credit - ThisUser.Debit);
        'H': Text := cstrl(ThisUser.UK);
        'I': Text := cstrl(ThisUser.Uploads);
        'J': Text := cstrl(ThisUser.DK);
        'K': Text := cstrl(ThisUser.Downloads);
        'L': Text := cstrl(ThisUser.TodayDK);
        'M': Text := cstrl(ThisUser.TodayDL);
        'N': Text := cstrl(ThisUser.FilePoints);
        'O': Text := cstrl(ThisUser.TotalTime);
        'P': Text := cstrl(ThisUser.TotalCalls);
        'Q': Text := cstrl(ThisUser.TodayCalls);
        'R': Text := cstrl(ThisUser.Illegal);
        'S': Text := cstrl(ThisUser.TBToday);
        'T': Text := cstrl(ThisUser.TimeBank);
        'U': Text := ratiostr(ThisUser.Uploads, ThisUser.Downloads);
        'V': Text := ratiostr(ThisUser.UK, ThisUser.DK);
        else Unknown := True;
      end;
    'U':
      case Code of
        'A': Text := ThisUser.Location;
        'B': Text := ThisUser.Street;
        'C': Text := ThisUser.PostalCode;
        'D': Text := ThisUser.VoicePh;
        'E': Text := ThisUser.DataPh;
        'F': Text := Copy(ThisUser.RealName, 1, Pos(' ', ThisUser.RealName) - 1);
        'G':
          if ThisUser.Gender = 'M' then Text := LangStr(201)
          else if ThisUser.Gender = 'F' then Text := LangStr(202)
          else Text := LangStr(7);
        'H': Text := ThisUser.Name;
        'I': Text := unix2ufmt(ThisUser.LastDate);
        'J': Text := COMMON.ctime(ThisUser.LastDate);
        'K': Text := str2ufmt(ThisUser.FirstDate);
        'L':
          begin
            I := Length(ThisUser.RealName);
            while (ThisUser.RealName[I] <> ' ') and (I > 1) do
            begin
              Text := Copy(ThisUser.RealName, I, Length(ThisUser.RealName) - I + 1);
              Dec(I);
            end;
          end;
        'M':
          if ThisUser.Mailbox = 'CLOSED' then Text := LangStr(236)
          else if ThisUser.Mailbox <> '' then Text := LangStr(237) + ThisUser.Mailbox
          else Text := LangStr(235);
        'N': Text := cstrl(CurrentUserNum);
        'O': Text := str2ufmt(ThisUser.BirthDate);
        'P': Text := cstrl(ageuser(ThisUser.BirthDate));
        'R': Text := ThisUser.RealName;
        'S': Text := cstrl(ThisUser.SL);
        'T':
          case ThisUser.UGraphics of
            1: Text := LangStr(220);
            2: Text := LangStr(219);
            3: Text := LangStr(221);
            else Text := LangStr(222);
          end;
        'U': Text := idstr(ThisUser.UserID);
        'V':
          case ThisUser.Fallback of
            1: Text := LangStr(220);
            2: Text := LangStr(219);
            3: Text := LangStr(221);
            else Text := LangStr(9);
          end;
        'W': Text := cstrl(ThisUser.UGraphics);
        'X':
          if ThisUser.ExpireDate <> '' then
            Text := cstrl((str2unix(ThisUser.ExpireDate) - COMMON.ltime) div 86400)
          else Text := LangStr(10);
        'Y':
          if ThisUser.ExpireDate <> '' then Text := str2ufmt(ThisUser.ExpireDate)
          else Text := LangStr(10);
        'Z':
          begin
            ReadValidationLevel(ThisUser.Level);
            Text := CurrentLevel.Desc;
          end;
        else Unknown := True;
      end;
    'V':
      case Code of
        'A': Text := syn(hiddenlog in ThisUser.Flags);
        'B': Text := syn(hiddenlist in ThisUser.Flags);
        'C': Text := onoff(clsmsg in ThisUser.Flags);
        'D': Text := ndatefmt(ThisUser.datefmt);
        'E':
          case ThisUser.FSEType of
            0: Text := LangStr(10);
            1: Text := LangStr(11);
            2: Text := LangStr(12);
          end;
        'F': Text := onoff(flinput in ThisUser.Flags);
        'G':
          case CountryCode of
            1: Text := LangStr(154);
            2: Text := LangStr(155);
            3: Text := LangStr(156);
          end;
        'H': Text := onoff(hotkey in ThisUser.Flags);
        'I': Text := ThisUser.Notes[1];
        'J': Text := ThisUser.Notes[2];
        'K': Text := ThisUser.Notes[3];
        'L': Text := CurLanguage.Desc;
        'M': Text := CurLanguage.FileName;
        'N': Text := ThisUser.Mailbox;
        'P': Text := onoff(pause in ThisUser.Flags);
        'S': Text := cstrl(ThisUser.PageLen);
        'T':
          if ThisUser.DefProtocol = '!' then Text := LangStr(9)
          else
          begin
            LoadProtocol(ThisUser.DefProtocol);
            Text := Protocol.Desc;
          end;
        'U': Text := ThisUser.Comment;
        'V': Text := ThisUser.language;
        'W': Text := cstrl(ThisUser.LineLen);
        'X': Text := onoff(not (novice in ThisUser.Flags));
        else Unknown := True;
      end;
    else Unknown := True;
  end;
  if not allowmci then Unknown := True;
  if Unknown then Text := '~' + Prefix + Code;
  ExpandToken := Text;
end;

{ Update Pass during mci. }
function mci(S: String): String;
var
  Pass: Integer;
  ReplaceWith, ReplaceChar: Char;  { Replace with and replace character for mci }
  LeftWidth, RightWidth, CenterWidth: Byte;  { Left width, right width and center width for mci }
  DateOnly, NoSpaces, Lower, Upper, Mixed, StripColors: Boolean;  { Date only through strip colors flag for mci }

  { Reset token options and update ReplaceWith. }
  procedure ResetTokenOptions;
  begin
    ReplaceWith := #0;
    ReplaceChar := #0;
    LeftWidth := 0;
    RightWidth := 0;
    CenterWidth := 0;
    DateOnly := False;
    StripColors := False;
    Upper := False;
    Mixed := False;
    Lower := False;
    NoSpaces := False;
  end;

  { Expand pass and update TextLength. }
  procedure ExpandPass;
  var
    I, TextLength: Integer;  { I and text length for ExpandPass }
    Fill, Code: Char;  { Fill and code for ExpandPass }
    Digits: String[15];  { Digits for ExpandPass }
    Token, ResultText: String;  { Token and result text for ExpandPass }
  begin
    ResultText := '';
    ResetTokenOptions;
    TextLength := Length(S);
    for I := 1 to TextLength do
    begin
      Code := S[I];
      if (Code = '~') and (I < TextLength - 1) then
      begin
        if (S[I + 1] = 'E') and allowmci then
          case S[I + 2] of
            'E', 'F', 'L', 'R', 'C':
              begin
                Code := S[I + 2];
                if Code = 'F' then
                begin
                  Fill := S[I + 3];
                  Inc(I);
                end;
                Digits := '';
                while (I < TextLength - 2) and (S[I + 3] in ['0'..'9']) do
                begin
                  Digits := Digits + S[I + 3];
                  Inc(I);
                end;
                case Code of
                  'E': ResultText := ResultText + replicate(' ', value(Digits));
                  'F': ResultText := ResultText + replicate(Fill, value(Digits));
                  'L': LeftWidth := value(Digits);
                  'R': RightWidth := value(Digits);
                  'C': CenterWidth := value(Digits);
                end;
              end;
            'P':
              if I < TextLength - 2 then
              begin
                ReplaceChar := S[I + 3];
                ReplaceWith := S[I + 4];
                Inc(I, 2);
              end;
            'N': NoSpaces := True;
            'S': StripColors := True;
            'D': DateOnly := True;
            'U': Upper := True;
            'M': Mixed := True;
            'W': Lower := True;
            else ResultText := ResultText + '~' + S[I + 1] + S[I + 2];
          end
        else
        begin
          Token := ExpandToken(S[I + 1], S[I + 2]);
          if DateOnly then
            if Token[5] = '/' then Delete(Token, 1, 2)
            else Delete(Token, 7, 2);
          if ReplaceWith <> #0 then Token := substitute(Token, ReplaceChar, ReplaceWith);
          if StripColors then Token := stripmci(Token);
          if LeftWidth > 0 then Token := mln(Token, LeftWidth);
          if RightWidth > 0 then Token := mrn(Token, RightWidth);
          if CenterWidth > 0 then Token := mln(centre(Token, CenterWidth), CenterWidth);
          if Upper then Token := allcaps(Token);
          if Lower then Token := lowcase(Token);
          if Mixed then Token := caps(Token);
          if NoSpaces then Token := sqoutsp(Token);
          ResultText := ResultText + Token;
          ResetTokenOptions;
        end;
        Inc(I, 2);
      end
      else ResultText := ResultText + Code;
    end;
    S := ResultText;
  end;

begin
  if Pos('~', S) > 0 then
    for Pass := 1 to 2 do ExpandPass;
  mci := S;
end;

{ Return DisplayLength. }
function lennmci(S: String): Integer;
var
  I, TextLength, DisplayLength: Integer;  { I, text length and display length for lennmci }
begin
  if (Pos('|', S) = 0) and (Pos('`', S) = 0) then
    DisplayLength := Length(S)
  else
  begin
    DisplayLength := 0;
    TextLength := Length(S);
    for I := 1 to TextLength do
      if (S[I] <> #11) and (S[I] <> #14) then
        if (S[I] = '|') and (I < TextLength - 1) then
        begin
          Inc(I);
          if not (S[I] in ['0'..'3']) then Inc(DisplayLength, 2)
          else
          begin
            Inc(I);
            case S[I - 1] of
              '0'..'2': if not (S[I] in ['0'..'9']) then Inc(DisplayLength, 3);
              '3': if not (S[I] in ['0'..'1']) then Inc(DisplayLength, 3);
            end;
          end;
        end
        else if (S[I] = '`') and (I < TextLength - 1) then
        begin
          Inc(I);
          if not (S[I] in ['0'..'9', 'A'..'F']) then Inc(DisplayLength, 2)
          else
          begin
            Inc(I);
            if not (S[I] in ['0'..'9', 'A'..'F']) then Inc(DisplayLength, 3);
          end;
        end
        else Inc(DisplayLength);
  end;
  lennmci := DisplayLength;
end;

{ Parse the supplied text as a number. }
function value(S: String): LongInt;
var
  ErrorAt: Integer;  { Error at for value }
  Number: LongInt;  { Number for value }
begin
  Number := 0;
  if S <> '' then
  begin
    Val(S, Number, ErrorAt);
    if ErrorAt <> 0 then Val(Copy(S, 1, ErrorAt - 1), Number, ErrorAt);
  end;
  value := Number;
end;

{ Format a long integer for display. }
function cstrl(Value: LongInt): String;
var
  Text: String[16];  { Text for cstrl }
begin
  Str(Value, Text);
  cstrl := Text;
end;

{ Pad the field on the left with zeroes. }
function zeropad(Value, Width: LongInt): String;
var
  Text: String[16];  { Text for zeropad }
begin
  Str(Value, Text);
  while Length(Text) < Width do Text := '0' + Text;
  if Length(Text) > Width then Text := Copy(Text, Length(Text) - Width + 1, 2);
  zeropad := Text;
end;

{ Left-align a decimal number in the requested width. }
function mn(L, Width: LongInt): String;
begin
  mn := mln(cstrl(L), Width);
end;

{ Right-align a decimal number in the requested width. }
function mnr(L, Width: LongInt): String;
begin
  mnr := mrn(cstrl(L), Width);
end;

{ Return ResultText. }
function stripmci(S: String): String;
var
  ResultText: String;  { Result text for stripmci }
  I, UnusedIndex: Integer;  { I and unused index for stripmci }
begin
  ResultText := '';
  I := 1;
  while I <= Length(S) do
  begin
    case S[I] of
    '|': begin
      Inc(I);
      if not ((I <= Length(S)) and (S[I] in ['0'..'3'])) then
      begin
        ResultText := ResultText + '|';
        Dec(I);
      end
      else
      begin
        Inc(I);
        if not ((I <= Length(S)) and (S[I] in ['0'..'9'])) then
        begin
          ResultText := ResultText + '|';
          Dec(I, 2);
        end;
      end;
    end;
    '`': begin
      Inc(I);
      if not ((I <= Length(S)) and (S[I] in ['0'..'9', 'A'..'F'])) then
      begin
        ResultText := ResultText + '`';
        Dec(I);
      end
      else
      begin
        Inc(I);
        if not ((I <= Length(S)) and (S[I] in ['0'..'9', 'A'..'F'])) then
        begin
          ResultText := ResultText + '`';
          Dec(I, 2);
        end;
      end;
    end;
    else ResultText := ResultText + S[I];
    end;
    Inc(I);
  end;
  stripmci := ResultText;
end;

{ Convert the string to uppercase. }
function allcaps(S: String): String;
var
  I: Integer;
begin
  for I := 1 to Length(S) do S[I] := UpCase(S[I]);
  allcaps := S;
end;

{ Convert one character to lowercase. }
function tolower(C: Char): Char;
begin
  if isupper(C) then tolower := Chr(Ord(C) + 32)
  else tolower := C;
end;

{ Convert the string to lowercase. }
function lowcase(S: String): String;
var
  I: Integer;
begin
  for I := 1 to Length(S) do S[I] := tolower(S[I]);
  lowcase := S;
end;

{ Capitalize the supplied text. }
function caps(S: String): String;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if isupper(S[I]) then S[I] := Chr(Ord(S[I]) + 32);
  for I := 1 to Length(S) do
    if not isalpha(S[I]) then
      if not isupper(S[I + 1]) then S[I + 1] := UpCase(S[I + 1]);
  S[1] := UpCase(S[1]);
  caps := S;
end;

{ Remove embedded spaces. }
function sqoutsp(S: String): String;
var
  ResultText: String;  { Result text for sqoutsp }
  I: Integer;
begin
  ResultText := '';
  for I := 1 to Length(S) do
    if S[I] <> ' ' then
      ResultText := ResultText + S[I];
  sqoutsp := ResultText;
end;

{ Remove leading spaces. }
function ltrim(S: String): String;
var
  Index: Integer;  { Index into S }
begin
  Index := 1;
  while (Index <= Length(S)) and (S[Index] = ' ') do Inc(Index);
  ltrim := Copy(S, Index, 255);
end;

{ Pad or trim the right edge to fit the visible width. }
function mln(S: String; Width: Integer): String;
begin
  while lennmci(S) < Width do S := S + ' ';
  while lennmci(S) > Width do S[0] := Chr(Length(S) - 1);
  mln := S;
end;

{ Remove trailing spaces. }
function rtrim(S: String): String;
var
  I: Integer;
begin
  I := Length(S);
  while (I > 0) and (S[I] = ' ') do
  begin
    Dec(I);
    S[0] := Chr(I);
  end;
  rtrim := S;
end;

{ Pad or trim the left edge to fit the visible width. }
function mrn(S: String; Width: Integer): String;
begin
  while lennmci(S) < Width do S := ' ' + S;
  while lennmci(S) > Width do Delete(S, 1, 1);
  mrn := S;
end;

{ Center the supplied text within the available width. }
function centre(S: String; Width: Integer): String;
var
  I: Integer;
begin
  if lennmci(S) < Width then
    for I := 1 to (Width - lennmci(S)) div 2 do S := ' ' + S;
  centre := S;
end;

{ Remove surrounding spaces. }
function trim(S: String): String;
begin
  S := ltrim(S);
  trim := rtrim(S);
end;

{ Strip drive and directory prefixes to leave the file name. }
function stripname(S: String): String;
var
  Delimiter: Integer;  { Delimiter for stripname }

  { Locate the drive separator or a slash in the remaining path. }
  function FindDelimiter: Integer;
  begin
    Delimiter := Pos(':', S);
    if Delimiter = 0 then Delimiter := Pos('\', S);
    if Delimiter = 0 then Delimiter := Pos('/', S);
    FindDelimiter := Delimiter;
  end;

begin
  while FindDelimiter <> 0 do S := Copy(S, Delimiter + 1, 255);
  stripname := S;
end;

{ Replace matching text in the supplied string. }
function substitute(S, Find, Repl: String): String;
var
  Position: Integer;  { Position for substitute }
  ResultText: String;  { Result text for substitute }
begin
  ResultText := '';
  Position := Pos(Find, S);
  while Position > 0 do
  begin
    ResultText := ResultText + Copy(S, 1, Position - 1) + Repl;
    Delete(S, 1, Length(Find) + Position - 1);
    Position := Pos(Find, S);
  end;
  substitute := ResultText + S;
end;

{ Choose between the two labels according to the switch. }
function aonoff(Condition: Boolean; YesText, NoText: String): String;
begin
  if Condition then
    aonoff := YesText
  else
    aonoff := NoText;
end;

{ Render a Boolean setting as an on or off label. }
function onoff(Value: Boolean): String;
begin
  if Value then onoff := LangStr(4)
  else onoff := LangStr(5);
end;

{ Format a yes or no response. }
function syn(Value: Boolean): String;
begin
  if Value then syn := LangStr(1)
  else syn := LangStr(2);
end;

{ Format a yes or no response. }
function yesno(Value: Boolean): String;
begin
  if Value then yesno := LangStr(13)
  else yesno := LangStr(14);
end;

{ Evaluate verline using Mode and DecodeName. }
function verline(Mode: Word): String;
begin
  if Mode = 1 then
    verline := DecodeName('34'#3'2;206%3w'#21#21#4'w'#1'2%$>89w'#183#31'2'#8#15'B') + BBSVersionText + RegistrationName
  else if Mode = 2 then
    verline := DecodeName('38'#4'(7>5. /3gv~~skv~~qg%>g'#19'.*g'#20'35.,"igg'#6'++g5. /34g5"4"51"#iur'#127)
  else if Mode = 4 then
    verline := DecodeName('5E:'#8#29'EI#'#28#7#12'I[PEIXPP_IAXYSZZ'#25'@'#212'[^r')
  else verline := '';
end;

{ Return the result of LangStr. }
function timerange(StartTime, EndTime: Word): String;
begin
  if StartTime <> EndTime then
    timerange := zeropad(StartTime div 60, 2) + ':' + zeropad(StartTime mod 60, 2) +
      '..' + zeropad(EndTime div 60, 2) + ':' + zeropad(EndTime mod 60, 2)
  else timerange := LangStr(6);
end;

{ Format the access requirements as flags. }
function arflags(var Flags: ACRqs): String;
var
  C: Char;
  Display: String[26];  { Display for arflags }
begin
  Display := '';
  for C := 'A' to 'Z' do
    if C in Flags then Display := Display + C
    else Display := Display + '-';
  arflags := Display;
end;

{ Format the account flags for display. }
function acflags(var Flags: UFlags): String;
var
  Flag: UFlag;
  Display: String[20];  { Display for acflags }
begin
  Display := '';
  for Flag := rlogon to rpostecho do
    if Flag in Flags then Display := Display + Copy('LCFA*ENPKMG', Ord(Flag) + 1, 1)
    else Display := Display + '-';
  Display := Display + '/';
  for Flag := fnodlratio to ftimepercall do
    if Flag in Flags then Display := Display + Copy('12345678', Ord(Flag) - 10, 1)
    else Display := Display + '-';
  acflags := Display;
end;

{ Repeat the supplied text the requested number of times. }
function replicate(S: String; Count: Integer): String;
var
  ResultText: String;  { Result text for replicate }
begin
  ResultText := '';
  while Count > 0 do
  begin
    ResultText := ResultText + S;
    Dec(Count);
  end;
  replicate := ResultText;
end;

{ Apply the selection highlight. }
function highlight(S, Search: String): String;
var
  SearchLength, Position: Integer;  { Search length and position for highlight }
  ResultText: String;  { Result text for highlight }
begin
  SearchLength := Length(Search);
  if SearchLength = 0 then highlight := S
  else
  begin
    ResultText := '';
    Position := Pos(Search, allcaps(S));
    while Position > 0 do
    begin
      ResultText := ResultText + Copy(S, 1, Position - 1) + #11 + LangStr(82) +
        Copy(S, Position, SearchLength) + #14;
      Delete(S, 1, Position + SearchLength - 1);
      Position := Pos(Search, allcaps(S));
    end;
    highlight := ResultText + S;
  end;
end;

end.
