unit CUSER;

{ User registration and settings, including IEMSI defaults and terminal detection. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

var
  AllowedNameChars: CharSet;  { Allowed name chars in CUSER }
  searchkey: String[71];  { Searchkey in CUSER }

procedure cstuff(Field, Mode: Byte; SysopEdit: Boolean; var User: UserRec; UserNum: Integer);

procedure detectemu(var Rip, Avatar, Ansi: Boolean);

function ageuser(BirthDate: String): Byte;

procedure namechars(AllowHighBit: Boolean; var Allowed: CharSet);
function trashname(Name: String): Boolean;

implementation

uses
  LANGUAGE, TimeJunk, Fossil, Logon2, Common3, ProtList;

const
  ProbeTimeout: LongInt = 6;

{ Return Years after calling Unix2DT. }
function ageuser(BirthDate: String): Byte;
var
  ReservedDate: String[8];  { Reserved storage }
  BirthDay, BirthMonth, BirthYear: Word;  { Birth day, birth month and birth year for ageuser }
  Today: DateTimeRec;  { Working DateTimeRec record }
  Years: ShortInt;  { Years for ageuser }
begin
  Unix2DT(LTime, Today);
  BirthMonth := value(Copy(BirthDate, 1, 2));
  BirthDay := value(Copy(BirthDate, 4, 2));
  BirthYear := value(Copy(BirthDate, 7, 2)) + 1900;
  Years := Today.Year - BirthYear - 1;
  if Today.Month > BirthMonth then Years := Years + 1
  else if (Today.Month = BirthMonth) and (Today.Day >= BirthDay) then Years := Years + 1;
  if Years < 0 then ageuser := 0
  else ageuser := Years;
end;


{ Update Allowed during namechars. }
procedure namechars(AllowHighBit: Boolean; var Allowed: CharSet);
begin
  if AllowHighBit then Allowed := [#32..#58, #60..#125, #128..#254]
  else Allowed := [#32..#58, #60..#125];
end;

{ Access TRASHCAN.TXT. }
function trashname(Name: String): Boolean;
var
  Reserved: Word;  { Reserved storage }
  Line, Search: String;  { Line and search for trashname }
  Trash: Text;  { File opened using Config.DataPath }
  Wildcard, IsTrash: Boolean;  { Wildcard and is trash flag for trashname }
begin
  IsTrash := True;
  Name := allcaps(Name);
  if (Name = 'SYSOP') or (Name = 'NEW') then
  begin
    trashname := True;
    Exit;
  end;
  Assign(Trash, Config.DataPath + 'TRASHCAN.TXT');
  OpenFile(Trash, -1, 0);
  if IOResult = 0 then
  begin
    Search := ' ' + Name + ' ';
    {$I+}
    while not Eof(Trash) do
    begin
      ReadLn(Trash, Line);
      Line := allcaps(Line);
      Wildcard := False;
      if Length(Line) > 0 then Wildcard := Line[1] = '*';
      if Line[Length(Line)] = #1 then Line[0] := Chr(Length(Line) - 1);
      if not Wildcard then Line := ' ' + Line + ' '
      else Line := Copy(Line, 2, 255);
      if Pos(Line, Search) <> 0 then IsTrash := False;
    end;
    Close(Trash);
    {$I-}
  end;
  trashname := not IsTrash;
end;

{ Update Rip and Avatar during detectemu. }
procedure detectemu(var Rip, Avatar, Ansi: Boolean);
var
  Started: LongInt;  { Started for detectemu }
  FirstColumn, SecondColumn: Integer;  { First column and second column for detectemu }
  Reply, AnsiEnd, RipEnd: String[10];  { Reply, ANSI end and rip end for detectemu }
  C: Char;
begin
  Rip := False;
  Avatar := False;
  Ansi := False;
  if spd = 'KB' then Ansi := not Config.MonoScreen
  else
  begin
    Com_Tx_String(#27'[!'#27'[6n'#8#8#8#8#8#8#8);
    RipEnd := 'RIPSCRIP';
    AnsiEnd := #27'[R';
    Started := LTime;
    repeat
      if not Com_Rx_Empty then
      begin
        C := Com_Rx;
        if C = #27 then Reply := ''
        else Reply := Reply + C;
        if C = RipEnd[1] then Delete(RipEnd, 1, 1);
        if C = AnsiEnd[1] then Delete(AnsiEnd, 1, 1);
        if AnsiEnd = '' then Started := LTime - ProbeTimeout - 1;
      end;
    until (LTime - Started > ProbeTimeout) or HangUp;
    Rip := RipEnd = '';
    Ansi := AnsiEnd = '';
    if Ansi and (Pos(';', Reply) > 0) then
    begin
      Delete(Reply, 1, Pos(';', Reply));
      Delete(Reply, Length(Reply), 1);
      FirstColumn := value(Reply);
      Com_Tx_String(#25' '#15#27'[6n'#8#8#8#8#8#8#8);
      AnsiEnd := #27'[R';
      Started := LTime;
      repeat
        if not Com_Rx_Empty then
        begin
          C := Com_Rx;
          if C = #27 then Reply := ''
          else Reply := Reply + C;
          if C = AnsiEnd[1] then Delete(AnsiEnd, 1, 1);
          if AnsiEnd = '' then Started := LTime - ProbeTimeout - 1;
        end;
      until (LTime - Started > ProbeTimeout) or HangUp;
      if (AnsiEnd = '') and (Pos(';', Reply) > 0) then
      begin
        Delete(Reply, 1, Pos(';', Reply));
        Delete(Reply, Length(Reply), 1);
        SecondColumn := value(Reply);
        Avatar := SecondColumn - FirstColumn > 5;
      end;
      Com_Tx_String(#13);
    end;
    Com_Flush_Rx;
  end;
end;

{ Update Attempts during cstuff. }
procedure cstuff(Field, Mode: Byte; SysopEdit: Boolean; var User: UserRec; UserNum: Integer);
var
  Done: Boolean;  { Signals completion of the loop }
  WaitKey: Char;  { Wait key for cstuff }
  Reserved: Word;  { Reserved storage }
  Attempts: Byte;  { Attempts for cstuff }

  { Select country using lprintn. }
  procedure SelectCountry;
  var
    Key: Char;  { Key for SelectCountry }
    Reserved: Byte;  { Reserved storage }
  begin
    CountryCode := Config.CountryInput;
    if CountryCode = 0 then
    begin
      lprintn(150);
      lprintn(151);
      lprintn(152);
      lprintn(153);
      lpromptn(157);
      onek(Key, '123');
      CountryCode := Ord(Key) - Ord('0');
    end;
    Done := True;
  end;

  { Call clearparams and setparam for cstuff. }
  function NameUnavailable(Name: String): Boolean;
  begin
    clearparams;
    setparam(1, Name);
    NameUnavailable := False;
    if searchuser(Name, False) >= 0 then
    begin
      lprintn(162);
      NameUnavailable := True;
    end
    else if trashname(Name) then
    begin
      lprintn(163);
      NameUnavailable := True;
    end;
  end;

  { Update Accepted and Name for cstuff. }
  procedure ConfirmPlainName(var Name: String; var Accepted: Boolean);
  begin
    Accepted := True;
    nl;
    if Config.KillColor then Name := stripcolor(Name);
    clearparams;
    setparam(1, caps(Name));
    if caps(Name) = Name then
    begin
      if not pynq(LangStr($9E), True) then Accepted := False;
    end
    else if pynq(LangStr(158), False) then
      Name := caps(Name)
    else
    begin
      setparam(1, Name);
      if not pynq(LangStr($9E), True) then Accepted := False;
    end;
  end;

  { Set alias and update Answer. }
  procedure SetAlias;
  var
    Answer: String[36];  { Answer from trim }
    UseIemsi: Boolean;  { Use iemsi flag for SetAlias }
  begin
    Answer := '';
    if not Config.AllowAlias then
    begin
      User.Name := User.RealName;
      Done := True;
      Exit;
    end;
    UseIemsi := (Mode = 1) and (Attempts = 1) and Boolean(iemsiok) and Config.NewIemsi;
    if UseIemsi then Answer := IemsiSession.Handle
    else
    begin
      namechars(Config.HighBitInfo, AllowedNameChars);
      NodelistInputHelp := User.RealName;
      clearparams;
      setparam(1, User.RealName);
      inputmain(LangStr(161), Answer, AllowedNameChars, 0, 36, 0, 0);
      if Answer = '' then Answer := User.RealName;
    end;
    Answer := trim(Answer);
    if Answer = '' then
    begin
      Done := False;
      Exit;
    end;
    if allcaps(Answer) = allcaps(User.RealName) then Done := True
    else Done := not NameUnavailable(Answer);
    if Done and not UseIemsi then ConfirmPlainName(Answer, Done);
    if not Done then Exit;
    if Answer = User.Name then Exit;
    if Mode <> 1 then
    begin
      if allcaps(User.Name) <> allcaps(User.RealName) then DeleteUserIdx(User.Name);
      if allcaps(Answer) <> allcaps(User.RealName) then AddUserIdx(Answer, UserNum);
    end;
    User.Name := Answer;
  end;

  { Set real name and update UseIemsi. }
  procedure SetRealName;
  var
    Answer: String[36];  { Answer from trim }
    UseIemsi: Boolean;  { Use iemsi flag for SetRealName }
  begin
    UseIemsi := (Mode = 1) and (Attempts = 1) and Boolean(iemsiok) and Config.NewIemsi;
    if UseIemsi then Answer := IemsiSession.RealName
    else
    begin
      Answer := '';
      namechars(Config.HighBitInfo, AllowedNameChars);
      inputmain(LangStr(160), Answer, AllowedNameChars, 0, 36, 0, 0);
    end;
    Answer := trim(Answer);
    if Pos(' ', Answer) = 0 then
    begin
      lprintn(159);
      Done := False;
    end
    else
    begin
      if Answer = '' then
      begin
        Done := False;
        Exit;
      end;
      if (allcaps(Answer) = allcaps(User.RealName))
        or (allcaps(Answer) = allcaps(User.Name)) then Done := True
      else Done := not NameUnavailable(Answer);
      if Done and not UseIemsi then ConfirmPlainName(Answer, Done);
      if not Done then Exit;
      if Answer = User.RealName then Exit;
      if Mode <> 1 then
      begin
        if allcaps(User.Name) <> allcaps(User.RealName) then DeleteUserIdx(User.RealName);
        if allcaps(Answer) <> allcaps(User.Name) then AddUserIdx(Answer, UserNum);
      end;
      User.RealName := Answer;
      if not Config.AllowAlias then User.Name := Answer;
    end;
  end;

  { Set street and update User.Street. }
  procedure SetStreet;
  begin
    if (not Config.MailAddress) and (Mode <> 3) then
    begin
      User.Street := 'N/A';
      if Mode = 2 then lprintn(164);
      Done := True;
    end
    else
    begin
      namechars(Config.HighBitInfo, AllowedNameChars);
      inputmain(LangStr(165), User.Street, AllowedNameChars, 0, 30, 0, 0);
      Done := (Mode = 3) or (User.Street <> '');
    end;
    if Config.KillColor then User.Street := stripcolor(User.Street);
  end;

  { Set location and update User.Location. }
  procedure SetLocation;
  var
    City: String[30];  { City from trim }
    Region: String[2];  { Region for SetLocation }
  begin
    if Mode = 2 then SelectCountry;
    if (Mode = 3) or (CountryCode = 3) then
    begin
      namechars(Config.HighBitInfo, AllowedNameChars);
      inputmain(LangStr(172), User.Location, AllowedNameChars, 0, 30, 0, 0);
      User.Location := trim(User.Location);
    end
    else if (Mode = 1) and (Attempts = 1) and Boolean(iemsiok) and Config.NewIemsi then
      User.Location := IemsiSession.Location
    else
    begin
      City := '';
      Region := '';
      if (User.Location <> '') and (Pos(',', User.Location) > 1) then
      begin
        City := trim(Copy(User.Location, 1, Pos(',', User.Location) - 1));
        Region := Copy(trim(Copy(User.Location, Pos(',', User.Location) + 1, 20)), 1, 2);
      end;
      User.Location := '';
      namechars(Config.HighBitInfo, AllowedNameChars);
      inputmain(LangStr(166), City, AllowedNameChars, 0, 26, 0, 0);
      City := trim(City);
      if Length(City) < 2 then lprintn(167)
      else if Pos(',', City) > 0 then lprintn(168)
      else
      begin
        if CountryCode = 1 then input(LangStr(169), Region, 2, 1, 0)
        else input(LangStr(170), Region, 2, 1, 0);
        if Length(Region) < 2 then
        begin
          lprintn(171);
          User.Location := '';
        end
        else User.Location := City + ', ' + Region;
      end;
    end;
    if Config.KillColor then User.Location := stripcolor(User.Location);
    Done := User.Location <> '';
  end;

  { Set postal code and update User.PostalCode. }
  procedure SetPostalCode;
  begin
    if not Config.MailAddress and (Mode <> 3) then
    begin
      User.PostalCode := 'N/A';
      if Mode = 2 then lprintn(164);
      Done := True;
    end
    else
    begin
      if Mode = 2 then SelectCountry
      else if Mode = 3 then CountryCode := 3;
      case CountryCode of
        1: inputzipcode(LangStr(174), User.PostalCode, 1);
        2: inputzipcode(LangStr(175), User.PostalCode, 2);
        3: inputzipcode(LangStr(176), User.PostalCode, 3);
      end;
      Done := (Mode = 3) or (User.PostalCode <> '');
    end;
  end;

  { Set phone and update User.DataPh. }
  procedure SetPhone(Kind: Byte);
  var
    PhoneFormat: Byte;  { Phone format for SetPhone }
  begin
    if ((Kind = 1) and not Config.DataPh) or ((Kind = 2) and not Config.VoicePh) then
    begin
      if Kind = 1 then User.DataPh := 'N/A'
      else User.VoicePh := 'N/A';
      if Mode <> 1 then
        if Kind = 1 then lprintn(177)
        else lprintn(178);
      Done := True;
    end
    else
    begin
      if (Mode = 1) and (Attempts = 1) and Boolean(iemsiok) and Config.NewIemsi then
      begin
        if Kind = 1 then User.DataPh := IemsiSession.DataPh;
        if Kind = 2 then User.VoicePh := IemsiSession.VoicePh;
      end
      else
      begin
        if Mode = 2 then SelectCountry;
        PhoneFormat := 2;
        if (Mode <> 3) and (CountryCode <> 3) then PhoneFormat := 1;
        if Kind = 1 then inputphone(LangStr(179), User.DataPh, PhoneFormat)
        else inputphone(LangStr(180), User.VoicePh, PhoneFormat);
      end;
      if Mode = 3 then Done := True
      else if Kind = 1 then Done := User.DataPh <> ''
      else Done := User.VoicePh <> '';
    end;
  end;

  { Set password using lprintn. }
  procedure SetPassword(ShowIntro: Boolean);
  var
    Generated: String[10];  { Generated for SetPassword }
    Password, Confirm: String[20];  { Password and confirm for SetPassword }
    Key: Char;  { Key for SetPassword }

    { Enter new password and update Generated. }
    procedure EnterNewPassword;
    begin
      if (Mode <> 1) or (Attempts <> 1) or (iemsiok = 0) or not Config.NewIemsi then
        if Config.AutoPassword then
        begin
          Generated := '';
          while Length(Generated) < 10 do
          begin
            repeat
              Key := Chr(Random(91));
            until Key >= 'A';
            Generated := Generated + Key;
          end;
          clearparams;
          setparam(1, Generated);
          lprintn(181);
          if pynq(LangStr(183), False) then
          begin
            lprintn(184);
            User.PWText := Generated;
            if Config.HiddenPW then FillChar(User.PWText, SizeOf(User.PWText), 0);
            User.PWCRC := crc32str(Generated);
            User.PWDate := STime;
            Done := True;
            Exit;
          end
          else nl;
        end;
      if (Mode = 1) and (Attempts = 1) and Boolean(iemsiok) and Config.NewIemsi then
        Password := IemsiSession.Password
      else
      begin
        if ShowIntro then printf('PASSWORD');
        Password := '';
        lprintn(185);
        inputmain(aonoff(Attempts = 1, LangStr(186), LangStr(187)),
          Password, [#32..#58, #60..#254], Ord(LangChar(343, 1)), 20, 1, 0);
      end;
      if Length(Password) < 4 then
      begin
        lprintn(188);
        Exit;
      end;
      if (Pos(Password, User.Name) > 0) or (Pos(Password, User.RealName) > 0) then
      begin
        lprintn(189);
        Exit;
      end;
      if crc32str(Password) = User.PWCRC then
      begin
        lprintn(190);
        Exit;
      end;
      if (Mode = 1) and (Attempts = 1) and Boolean(iemsiok) and Config.NewIemsi then
        Confirm := IemsiSession.Password
      else
      begin
        Confirm := '';
        inputmain(LangStr(191), Confirm, [#32..#58, #60..#254], Ord(LangChar(343, 1)), 20, 1, 0);
      end;
      if Confirm = Password then
      begin
        if crc32str(Password) <> User.PWCRC then User.PWDate := STime;
        User.PWText := Password;
        if Config.HiddenPW then FillChar(User.PWText, SizeOf(User.PWText), 0);
        User.PWCRC := crc32str(Password);
        Done := True;
      end
      else lprintn(192);
    end;

  begin
    nl;
    Done := False;
    case Mode of
      1: EnterNewPassword;
      2:
        begin
          lprintn(194);
          Password := '';
          inputmain(LangStr(196), Password, [#32..#58, #60..#254], Ord(LangChar(343, 1)), 20, 1, 1);
          nl;
          if crc32str(Password) <> User.PWCRC then lprintn(197)
          else EnterNewPassword;
        end;
      3:
        begin
          if Config.HiddenPW then lprintn(195)
          else if crc32str(User.PWText) <> User.PWCRC then lprintn(207)
          else
          begin
            setparam(1, User.PWText);
            lprintn(206);
            setparam(1, '');
          end;
          Password := '';
          NodelistInputHelp := 'Aborted';
          inputmain(LangStr(187), Password, [#32..#58, #60..#255], 0, 20, 1, 0);
          if Password <> '' then
          begin
            User.PWDate := STime;
            User.PWText := Password;
            User.PWCRC := crc32str(Password);
            if Config.HiddenPW then FillChar(User.PWText, SizeOf(User.PWText), 0);
          end;
          Done := True;
        end;
    end;
  end;

  { Prompt for password change and update Attempts. }
  procedure PromptPasswordChange;
  begin
    nl;
    printf('CHANGEPW');
    if PrintfOk then lprintn(193);
    Attempts := 2;
    Mode := 1;
    SetPassword(False);
    nl;
  end;

  { Set birth date and update User.BirthDate. }
  procedure SetBirthDate;
  begin
    if (Mode <> 3) and not Config.DOB then
    begin
      User.BirthDate := '00/00/00';
      if Mode = 2 then lprintn(205);
      Done := True;
      Exit;
    end
    else if (Mode = 1) and (Attempts = 1) and Boolean(iemsiok) and Config.NewIemsi then
      User.BirthDate := StrftimeL('%m/%d/%y', IemsiSession.BirthDate)
    else
    begin
      if Mode <> 3 then printf('MONTHS');
      inputdate(LangStr(204), User.BirthDate);
    end;
    Done := (Length(User.BirthDate) = 8) and (ageuser(User.BirthDate) > 3);
  end;

  { Set gender using lpromptn. }
  procedure SetGender;
  var
    Key: Char;  { Key for SetGender }
  begin
    if not Config.Gender then
    begin
      Key := '*';
      if Mode = 2 then lprintn(200);
    end
    else if Mode = 3 then
    begin
      lpromptn(198);
      onek(Key, LangStr(203) + '*' + #13);
    end
    else
    begin
      lpromptn(199);
      onek(Key, LangStr(203) + #13);
    end;
    Done := True;
    if LangChar(203, 1) = Key then User.Gender := 'M'
    else if LangChar(203, 2) = Key then User.Gender := 'F'
    else if Key = '*' then User.Gender := '*'
    else Done := False;
  end;

  { Set notes and update Directory. }
  procedure SetNotes(Slot: Byte);
  var
    NoteFile: Text;  { File opened using Directory }
    Choices: array[1..30] of String[40];  { Choices table for SetNotes }
    Choice: Byte;  { Index into Choices }
    Directory: String[120];  { Directory for SetNotes }
    Count, I: Integer;  { Count and i for SetNotes }
  begin
    if LangStr(244 + (Slot - 1) * 4) = '' then
    begin
      User.Notes[Slot] := 'N/A';
      Done := True;
    end
    else
    begin
      printf('NOTES' + cstrl(Slot));
      nl;
      Directory := CurLanguage.TextPath;
      if Directory = '' then Directory := Config.TextPath
      else if CurLanguage.CheckText and not exist(Directory + 'NOTES' + cstrl(Slot) + '.TXT') then
        Directory := Config.TextPath;
      Assign(NoteFile, Directory + 'NOTES' + cstrl(Slot) + '.TXT');
      OpenFile(NoteFile, -1, 0);
      if IOResult = 0 then
      begin
        Count := 0;
        {$I+}
        while (Count < 29) and not Eof(NoteFile) do
        begin
          Inc(Count);
          ReadLn(NoteFile, Choices[Count]);
        end;
        Close(NoteFile);
        {$I-}
        Choices[Count + 1] := LangStr(243 + (Slot - 1) * 4);
        for I := 1 to Count + 1 do
        begin
          sprompt(mln('`07' + mln(cstrl(I) + '.', 4) +
            Choices[I], 33));
          if not Odd(I) then nl;
        end;
        if Odd(Count + 1) then nl;
        if iniq(LangStr(244 + (Slot - 1) * 4), Choice, 1, Count + 1) then
        begin
          if (Choice >= 1) and (Choice < Count + 1) then
          begin
            User.Notes[Slot] := Choices[Choice];
            Done := True;
          end;
          if Choice = Count + 1 then
          begin
            User.Notes[Slot] := '';
            namechars(Config.HighBitInfo, AllowedNameChars);
            inputmain(LangStr(245 + (Slot - 1) * 4), User.Notes[Slot], AllowedNameChars, 0, 40, 0, 0);
            Done := User.Notes[Slot] <> '';
          end;
        end;
      end
      else
      begin
        namechars(Config.HighBitInfo, AllowedNameChars);
        inputmain(LangStr(246 + (Slot - 1) * 4), User.Notes[Slot], AllowedNameChars, 0, 40, 0, 0);
        Done := User.Notes[Slot] <> '';
      end;
    end;
  end;

  { Set screen size and update User.LineLen. }
  procedure SetScreenSize;
  begin
    if Mode = 1 then
    begin
      User.LineLen := Config.LineLen;
      User.PageLen := Config.PageLen;
    end;
    nl;
    ini(LangStr(209), User.LineLen, 32, 132);
    ini(LangStr(208), User.PageLen, 4, 50);
    if User.PageLen > 50 then User.PageLen := 50;
    if User.PageLen < 4 then User.PageLen := 4;
    if User.LineLen < 32 then User.LineLen := 32;
    if User.LineLen > 132 then User.LineLen := 132;
    Done := True;
  end;

  { Prompt for graphics and update User.UGraphics. }
  procedure AskGraphics;
  var
    Choice: Byte;  { Selected option }
    Rip, Avatar, Ansi: Boolean;  { Rip, avatar and ANSI flag for AskGraphics }

    { Update Choice for AskGraphics. }
    procedure ReportGraphics(S: String; NewChoice: Byte);
    begin
      lprint(S);
      Choice := NewChoice;
    end;

  begin
    Done := True;
    if (spd <> 'KB') and (value(spd) < Config.GraphicsBaud) then
    begin
      lpromptn(373);
      User.UGraphics := 0;
      User.Fallback := 0;
    end
    else
    begin
      Choice := 1;
      lprintn(210);
      detectemu(Rip, Avatar, Ansi);
      Com_Flush_Rx;
      if Ansi then ReportGraphics(LangStr(211), 2);
      if Avatar then ReportGraphics(LangStr(212), 3);
      if Rip then ReportGraphics(LangStr(213), 4);
      if Choice = 1 then lprintn(214);
      lprintn(215);
      lprintn(216);
      lprintn(217);
      lprintn(218);
      NodelistInputHelp := cstrl(Choice);
      if iniq(LangStr(223), Choice, 1, 4) then begin end;
      User.Fallback := 0;
      User.UGraphics := Choice - 1;
      if User.UGraphics = 2 then
      begin
        if pynq(LangStr(224), True) then User.Fallback := 1;
      end
      else if User.UGraphics = 3 then
        if pynq(LangStr(224), True) then User.Fallback := 1
        else if pynq(LangStr(225), True) then User.Fallback := 2;
      if useron then
      begin
        lpromptn(226);
        repeat
          COMMON.getkey(WaitKey);
        until (WaitKey = #13) or HangUp;
        nl;
      end;
    end;
    Done := True;
  end;

  { Prompt for editor and update User.FSEType. }
  procedure AskEditor;
  begin
    if (Mode = 1) and (Attempts = 1) and Boolean(iemsiok) and Config.NewIemsi then
    begin
      if Pos('FSED', IemsiSession.Requests) > 0 then User.FSEType := 1
      else User.FSEType := 0;
      Done := True;
      Exit;
    end
    else if (Mode = 1) and (Config.FSE <> 0) then
    begin
      if Config.FSE = 1 then User.FSEType := 1
      else User.FSEType := 0;
      Done := True;
      Exit;
    end
    else
    begin
      lprintn(227);
      lprintn(228);
      lprintn(229);
      if iniq(LangStr(230), User.FSEType, 1, 3) then
      begin
        User.FSEType := User.FSEType - 1;
        Done := True;
      end;
    end;
  end;

  { Prompt for mail forwarding and update Answer. }
  procedure AskMailForwarding;
  var
    Recipient: Integer;  { Recipient from searchuser }
    Answer: String;  { Answer for AskMailForwarding }
  begin
    lprintn(231);
    Answer := User.Mailbox;
    input(LangStr(232), Answer, 36, 1, 0);
    nl;
    if Answer = '' then User.Mailbox := ''
    else
    begin
      Recipient := searchuser(Answer, False);
      if Recipient >= 0 then
      begin
        User.Mailbox := Answer;
        lprint(LangStr(233) + caps(User.Mailbox) + '.');
        syslog('Forwarding mail to ' + caps(User.Mailbox));
      end
      else lprintn(234);
    end;
  end;

  { Set mailbox and update User.Mailbox. }
  procedure SetMailbox;
  begin
    if User.Mailbox = 'CLOSED' then
    begin
      User.Mailbox := '';
      lprintn(238);
      syslog('Opened mailbox');
    end
    else if User.Mailbox <> '' then
    begin
      User.Mailbox := '';
      lprintn(239);
      syslog('Stopped mail forwarding');
    end
    else
    begin
      nl;
      if pynq(LangStr(241), False) then
      begin
        User.Mailbox := 'CLOSED';
        lprintn(240);
        syslog('Closed mailbox');
      end
      else if pynq(LangStr(242), False) then AskMailForwarding;
    end;
    Done := True;
  end;

  { Set language and update User.Language. }
  procedure SetLanguage;
  var
    Found: Boolean;  { Indicates a matching entry }
  begin
    if (Mode = 1) and (Config.Language <> '') then
    begin
      Found := False;
      OpenFile(LangFile, 64, SizeOf(LanguageRec));
      {$I+}
      while not Found and not Eof(LangFile) do
      begin
        Read(LangFile, CurLanguage);
        if CurLanguage.FileName = Config.Language then
        begin
          User.Language := Config.Language;
          Found := True;
        end;
      end;
      Close(LangFile);
      {$I-}
      if Found then
      begin
        LoadLanguage(CurLanguage.FileName);
        Done := True;
        Exit;
      end
      else sl1('Default language "' + Config.Language + '" not available.');
    end;
    SelectLanguage(Done, User, False);
  end;

  { Prompt for date format and update User.DateFmt. }
  procedure AskDateFormat;
  begin
    if (Mode = 1) and (Config.DateFmt <> 0) then
    begin
      User.DateFmt := Config.DateFmt - 1;
      Done := True;
      Exit;
    end
    else
    begin
      lprint(LangStr($FF) + '(' + Unix2Fmt(LTime, 0) + ')');
      lprint(LangStr(256) + '(' + Unix2Fmt(LTime, 1) + ')');
      lprint(LangStr(257) + '(' + Unix2Fmt(LTime, 2) + ')');
      if iniq(LangStr(258), User.DateFmt, 1, 3) then
      begin
        User.DateFmt := User.DateFmt - 1;
        Done := True;
      end;
    end;
  end;

  { Prompt for pause using Exclude. }
  procedure AskPause;
  begin
    if (Mode = 1) and (Attempts = 1) and Boolean(iemsiok) and Config.NewIemsi then
    begin
      if Pos('MORE', IemsiSession.Requests) > 0 then Include(User.Flags, pause)
      else Exclude(User.Flags, pause);
      Done := True;
    end
    else
    begin
      if Mode <> 1 then nl;
      case Mode of
        1:
          case Config.Pause of
            0: if pynq(LangStr($103), True) then Include(User.Flags, pause)
               else Exclude(User.Flags, pause);
            1: Include(User.Flags, pause);
            2: Exclude(User.Flags, pause);
          end;
        2, 3:
          if pynq(LangStr($103), True) then Include(User.Flags, pause)
          else Exclude(User.Flags, pause);
      end;
      Done := True;
    end;
  end;

  { Prompt for clear messages using Exclude. }
  procedure AskClearMessages;
  begin
    if Mode <> 1 then nl;
    case Mode of
      1:
        case Config.ClrScr of
          0: if pynq(LangStr($104), True) then Include(User.Flags, clsmsg)
             else Exclude(User.Flags, clsmsg);
          1: Include(User.Flags, clsmsg);
          2: Exclude(User.Flags, clsmsg);
        end;
      2, 3:
        if pynq(LangStr($104), True) then Include(User.Flags, clsmsg)
        else Exclude(User.Flags, clsmsg);
    end;
    Done := True;
  end;

  { Prompt for full line input using Exclude. }
  procedure AskFullLineInput;
  begin
    if Mode <> 1 then nl;
    case Mode of
      1:
        case Config.FLInput of
          0: if pynq(LangStr($105), False) then Include(User.Flags, flinput)
             else Exclude(User.Flags, flinput);
          1: Include(User.Flags, flinput);
          2: Exclude(User.Flags, flinput);
        end;
      2, 3:
        if pynq(LangStr($105), False) then Include(User.Flags, flinput)
        else Exclude(User.Flags, flinput);
    end;
    Done := True;
  end;

  { Prompt for hotkeys using Exclude. }
  procedure AskHotkeys;
  begin
    if (Mode = 1) and (Attempts = 1) and Boolean(iemsiok) and Config.NewIemsi then
    begin
      if Pos('HOT', IemsiSession.Requests) > 0 then Include(User.Flags, hotkey)
      else Exclude(User.Flags, hotkey);
      Done := True;
    end
    else
    begin
      if Mode <> 1 then nl;
      case Mode of
        1:
          case Config.Hotkeys of
            0: if pynq(LangStr($106), True) then Include(User.Flags, hotkey)
               else Exclude(User.Flags, hotkey);
            1: Include(User.Flags, hotkey);
            2: Exclude(User.Flags, hotkey);
          end;
        2, 3:
          if pynq(LangStr($106), True) then Include(User.Flags, hotkey)
          else Exclude(User.Flags, hotkey);
      end;
      Done := True;
    end;
  end;

  { Prompt for expert mode using Include. }
  procedure AskExpertMode;
  begin
    if Mode <> 1 then nl;
    if pynq(LangStr($107), False) then Exclude(User.Flags, novice)
    else Include(User.Flags, novice);
    Done := True;
  end;

  { Set protocol and update User.DefProtocol. }
  procedure SetProtocol;
  var
    Keys: String;  { Keys for SetProtocol }
    Key: Char;  { Key for SetProtocol }
  begin
    if (Mode = 1) and (Attempts = 1) and Boolean(iemsiok) and Config.NewIemsi then
      if Pos('ZMO', IemsiSession.Protocols) > 0 then
      begin
        LoadProtocol('Z');
        if Protocol.Active and ((Protocol.Desc <> '') and aacs1(User, Protocol.ACS, 1)) then
        begin
          User.DefProtocol := Key;
          Done := True;
          Exit;
        end;
      end;
    Done := False;
    ShowProtocols(False, True, Keys);
    lpromptn(266);
    onek(Key, Keys + #13);
    if Key <> #13 then
      if Key = '!' then
      begin
        Done := True;
        User.DefProtocol := Key;
      end
      else
      begin
        LoadProtocol(Key);
        setparam(1, Protocol.Desc);
        if pynq(LangStr(268), True) then
        begin
          Done := True;
          User.DefProtocol := Key;
        end;
      end;
  end;

  { Set graphics and update User.UGraphics. }
  procedure SetGraphics(Choice: Byte);
  begin
    if (spd <> 'KB') and (value(spd) < Config.GraphicsBaud) then
    begin
      lpromptn(373);
      User.UGraphics := 0;
      User.Fallback := 0;
    end
    else
    begin
      if Choice = 0 then Inc(User.UGraphics)
      else User.UGraphics := Choice - 1;
      if User.UGraphics > 4 then User.UGraphics := 0;
      case User.FSEType of
        0: lprint(LangStr(269) + LangStr(222));
        1: lprint(LangStr(269) + LangStr(220));
        2: lprint(LangStr(269) + LangStr(219));
        3: lprint(LangStr(269) + LangStr(221));
      end;
    end;
    Done := True;
  end;

  { Set editor and update User.FSEType. }
  procedure SetEditor(Choice: Byte);
  begin
    nl;
    if Choice > 0 then Inc(User.FSEType)
    else User.FSEType := Choice - 1;
    if User.FSEType > 2 then User.FSEType := 0;
    case User.FSEType of
      0: lprintn(270);
      1: lprintn(271);
      2: lprintn(272);
    end;
    Done := True;
  end;

  { Set date format and update User.DateFmt. }
  procedure SetDateFormat(Choice: Byte);
  begin
    if Choice = 0 then Inc(User.DateFmt)
    else User.DateFmt := Choice - 1;
    if User.FSEType > 2 then User.FSEType := 0;
    case User.DateFmt of
      0: lprintn(273);
      1: lprintn(274);
      2: lprintn(275);
    end;
    Done := True;
  end;

  { Set clear messages using Include. }
  procedure SetClearMessages(Choice: Byte);
  begin
    case Choice of
      0: if clsmsg in User.Flags then Exclude(User.Flags, clsmsg)
         else Include(User.Flags, clsmsg);
      1: Include(User.Flags, clsmsg);
      2: Exclude(User.Flags, clsmsg);
    end;
    if clsmsg in User.Flags then lprintn($114)
    else lprintn(277);
    Done := True;
  end;

  { Set full line input using Include. }
  procedure SetFullLineInput(Choice: Byte);
  begin
    case Choice of
      0: if flinput in User.Flags then Exclude(User.Flags, flinput)
         else Include(User.Flags, flinput);
      1: Include(User.Flags, flinput);
      2: Exclude(User.Flags, flinput);
    end;
    if flinput in User.Flags then lprintn($116)
    else lprintn(279);
    Done := True;
  end;

  { Set hotkeys using Include. }
  procedure SetHotkeys(Choice: Byte);
  begin
    case Choice of
      0: if hotkey in User.Flags then Exclude(User.Flags, hotkey)
         else Include(User.Flags, hotkey);
      1: Include(User.Flags, hotkey);
      2: Exclude(User.Flags, hotkey);
    end;
    if hotkey in User.Flags then lprintn($118)
    else lprintn(281);
    Done := True;
  end;

  { Set hidden listing using Include. }
  procedure SetHiddenListing(Choice: Byte);
  begin
    case Choice of
      0: if hiddenlist in User.Flags then Exclude(User.Flags, hiddenlist)
         else Include(User.Flags, hiddenlist);
      1: Include(User.Flags, hiddenlist);
      2: Exclude(User.Flags, hiddenlist);
    end;
  end;

  { Set pause using Include. }
  procedure SetPause(Choice: Byte);
  begin
    case Choice of
      0: if pause in User.Flags then Exclude(User.Flags, pause)
         else Include(User.Flags, pause);
      1: Include(User.Flags, pause);
      2: Exclude(User.Flags, pause);
    end;
    if pause in User.Flags then lprintn($11A)
    else lprintn(283);
    Done := True;
  end;

  { Set novice using Include. }
  procedure SetNovice(Choice: Byte);
  begin
    case Choice of
      0: if novice in User.Flags then Exclude(User.Flags, novice)
         else Include(User.Flags, novice);
      1: Include(User.Flags, novice);
      2: Exclude(User.Flags, novice);
    end;
    if novice in User.Flags then lprintn($11C)
    else lprintn(285);
    Done := True;
  end;

  { Handle AcceptDefault using Done. }
  procedure AcceptDefault;
  begin
    nl;
    Done := True;
  end;

  { Edit field. }
  procedure EditField(Selected, Choice: Byte);
  begin
    case Selected of
      1: SetRealName;
      51: SetGraphics(Choice);
      2: SetAlias;
      52: SetEditor(Choice);
      3: SetStreet;
      53: SetDateFormat(Choice);
      4: SetLocation;
      54: SetClearMessages(Choice);
      5: SetPostalCode;
      55: SetFullLineInput(Choice);
      6: SetPhone(1);
      56: SetHotkeys(Choice);
      7: SetPhone(2);
      57: SetPause(Choice);
      8: SetPassword(True);
      58: SetNovice(Choice);
      9: SetBirthDate;
      59: SetHiddenListing(Choice);
      10: SetGender;
      11: SetNotes(1);
      80: SelectCountry;
      12: SetNotes(2);
      13: SetNotes(3);
      82: PromptPasswordChange;
      14: SetScreenSize;
      83: AcceptDefault;
      15: AskGraphics;
      16: AskEditor;
      17: SetMailbox;
      18: SetLanguage;
      19: AskDateFormat;
      20: AskPause;
      21: AskClearMessages;
      22: AskFullLineInput;
      23: AskHotkeys;
      24: AskExpertMode;
      25: SetProtocol;
    end;
  end;

begin
  Done := False;
  Attempts := 0;
  case Mode of
    1: repeat
         Inc(Attempts);
         EditField(Field, Byte(SysopEdit));
       until Done or HangUp;
    2, 3: EditField(Field, Byte(SysopEdit));
  end;
end;

end.
