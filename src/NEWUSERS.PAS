unit NewUsers;

{ New-user registration. The welcome screens, registration and account save
  follow the corresponding paths in the Telegard 2.5 NEWUSERS unit. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

const
  NewUserFields: array[1..26] of Integer = (
    18, 15, 14, 1, 2, 80, 3, 4, 5, 7, 6, 9, 10, 11, 12, 13, 16, 19, 83, 20, 21, 22, 23, 25, 8, -1);

procedure twocol(LKey: Char; LText: String; LEnabled: Boolean;
  RKey: Char; RText: String; REnabled: Boolean);
function samephone(Phone, OtherData, OtherVoice: String): Boolean;
procedure newuser;

implementation

uses Common, Crt, CUser, Fossil, Logon2, Script, Sysop3, Sysop11;


{ Call lprompt and mln from twocol. }
procedure twocol(LKey: Char; LText: String; LEnabled: Boolean;
  RKey: Char; RText: String; REnabled: Boolean);
begin
  lprompt('`07' + aonoff(LEnabled, '(`0B' + LKey + '`07)', '   ') +
    mln(mci(LText), 45));
  if RText <> '' then
    lprompt('`07' + aonoff(REnabled, '(`0B' + RKey + '`07)', '   ') +
      mln(mci(RText), 28));
  nl;
end;

{ Compare the two phone numbers. }
function samephone(Phone, OtherData, OtherVoice: String): Boolean;
begin
  samephone := (((Phone = OtherData) or (Phone = OtherVoice)) and
    (Phone <> '000-000-0000') and (Phone <> '')) and (Phone <> 'N/A');
end;

{ Update HangUp and SavedUser during newuser. }
procedure newuser;
const
  { The retail reader uses these offsets in the 3.01 user record. }
  UserLineLen = 452;
  UserPageLen = 453;
  UserReserved2 = 456;
type
  TUserBytes = array[0..SizeOf(UserRec) - 1] of Byte;
var
  Key: Char;  { Key for newuser }
  I: Integer;
  SavedUser: UserRec;  { Data read from UserFile }
  Duplicate, Done: Boolean;  { Duplicate and done flag for newuser }
begin
  RegisteringUser := True;
  sl1('`0C *** `0BNew User`0C ***');
  printf('NEWUSER');
  if pynq(LangStr(110), True) then printf('NEWUSER1')
  else HangUp := True;
  SavedUser := ThisUser;
  FillChar(ThisUser, SizeOf(ThisUser), 0);
  ThisUser.QwkFromYou := True;
  ThisUser.QwkNews := Config.QwkNews <> 2;
  ThisUser.QwkWelcome := Config.QwkWelcome <> 2;
  ThisUser.QwkGoodbye := Config.QwkGoodbye <> 2;
  ThisUser.QwkNewFiles := Config.QwkNewFiles = 1;
  ThisUser.QwkSession := Config.QwkSession = 1;
  ThisUser.LastDate := ltime;
  ThisUser.FirstDate := Date;
  TUserBytes(ThisUser)[UserReserved2] := 32;
  ThisUser.LastConf := '@';
  ThisUser.LastFile := 1;
  ThisUser.QwkArc := Config.QwkArc;
  ThisUser.MacroPtr := -1;
  TUserBytes(ThisUser)[UserLineLen] := TUserBytes(SavedUser)[UserLineLen];
  TUserBytes(ThisUser)[UserPageLen] := TUserBytes(SavedUser)[UserPageLen];
  autoval(ThisUser, -1, True, Config.NewUserLevel);
  if not HangUp then
  begin
    I := 1;
    while (NewUserFields[I] <> -1) and not HangUp do
    begin
      cstuff(NewUserFields[I], 1, False, ThisUser, 1);
      Inc(I);
    end;
  end;
  if not HangUp then
  begin
    Done := False;
    repeat
      lprintn(111);
      twocol('A', LangStr(113), True, 'N', LangStr(126), True);
      twocol('B', LangStr(114), Config.AllowAlias, 'O', LangStr(127), True);
      twocol('C', LangStr(115), True, 'P', LangStr(128), True);
      twocol('D', LangStr(116), Config.MailAddress, 'Q', LangStr(129), Config.Language = '');
      twocol('E', LangStr(117), True, 'R', LangStr(130), Config.FSE = 0);
      twocol('F', LangStr(118), Config.MailAddress, 'S', LangStr(131), Config.DateFmt = 0);
      twocol('G', LangStr(119), Config.DataPh, 'T', LangStr(132), Config.Pause = 0);
      twocol('H', LangStr(120), Config.VoicePh, 'U', LangStr(133), Config.ClrScr = 0);
      twocol('I', LangStr(121), Config.DOB, 'V', LangStr(134), Config.FlInput = 0);
      twocol('J', LangStr(122), Config.Gender, 'W', LangStr(135), Config.Hotkeys = 0);
      twocol('K', LangStr(123), True, 'X', LangStr(136), True);
      twocol('L', LangStr(124), True, ' ', '', False);
      twocol('M', LangStr(125), True, ' ', '', False);
      lpromptn(112);
      onek(Key, 'ABCDEFGHIJKLMNOPQRSTUVXZ'^M);
      { Choices retain the original display and dispatch order. }
      case Key of
        'A': cstuff(1, 1, False, ThisUser, 1);
        'B': if Config.AllowAlias then cstuff(2, 1, False, ThisUser, 1);
        'C': cstuff(80, 1, False, ThisUser, 1);
        'D': cstuff(3, 1, False, ThisUser, 1);
        'E': cstuff(4, 1, False, ThisUser, 1);
        'F': cstuff(5, 1, False, ThisUser, 1);
        'G': cstuff(6, 1, False, ThisUser, 1);
        'H': cstuff(7, 1, False, ThisUser, 1);
        'I': cstuff(9, 1, False, ThisUser, 1);
        'J': cstuff(10, 1, False, ThisUser, 1);
        'K': cstuff(11, 1, False, ThisUser, 1);
        'L': cstuff(12, 1, False, ThisUser, 1);
        'M': cstuff(13, 1, False, ThisUser, 1);
        'N': cstuff(15, 1, False, ThisUser, 1);
        'O': cstuff(14, 1, False, ThisUser, 1);
        'P': cstuff(8, 1, False, ThisUser, 1);
        'Q': cstuff(18, 1, False, ThisUser, 1);
        'R': cstuff(16, 1, False, ThisUser, 1);
        'S': cstuff(19, 1, False, ThisUser, 1);
        'T': cstuff(20, 1, False, ThisUser, 1);
        'U': cstuff(21, 1, False, ThisUser, 1);
        'V': cstuff(22, 1, False, ThisUser, 1);
        'W': cstuff(23, 1, False, ThisUser, 1);
        'X': cstuff(25, 1, False, ThisUser, 1);
        'Z': Done := True;
      end;
    until Done or HangUp;
  end;
  if not HangUp then
  begin
    lpromptn(137);
    inchistory(19, 1);
    OpenFile(UserFile, 18, SizeOf(UserRec));
    {$I+}
    CurrentUserNum := FileSize(UserFile);
    NextUserID(ThisUser.UserID);
    Seek(UserFile, CurrentUserNum);
    Write(UserFile, ThisUser);
    Close(UserFile);
    {$I-}
    AddUserID(ThisUser.UserID, CurrentUserNum);
    AddUserIdx(ThisUser.Name, CurrentUserNum);
    if allcaps(ThisUser.Name) <> allcaps(ThisUser.RealName) then
      AddUserIdx(ThisUser.RealName, CurrentUserNum);
    newcomptables;
    lprintn(138);
    if Config.ScanPhone then
    begin
      lprintn(139);
      OpenFile(UserFile, 64, SizeOf(UserRec));
      Duplicate := False;
      I := 0;
      {$I+}
      while not Eof(UserFile) do
      begin
        Read(UserFile, SavedUser);
        {$I-}
        if I <> CurrentUserNum then
          if (samephone(ThisUser.DataPh, SavedUser.DataPh, SavedUser.VoicePh) and
               Config.DataPh) or
             ((samephone(ThisUser.VoicePh, SavedUser.DataPh, SavedUser.VoicePh) and
               Config.VoicePh) and
               (ThisUser.VoicePh <> ThisUser.DataPh)) then
          begin
            sl1('Duplicate # found -> ' + SavedUser.Name + ' (' + SavedUser.RealName + ')');
            Duplicate := True;
          end;
        Inc(I);
        {$I+}
      end;
      {$I-}
      if Duplicate then lprintn(140);
      {$I+} Close(UserFile); {$I-}
    end;
    nl;
    nl;
    useron := True;
    SetWindow(1, 1, 80, ScreenRows);
    ClrScr;
    schangewindow(not cwindowon, SystemSettings.CurWindow);
    cls;
    runscript('newuser', False);
    topscr;
  end;
  RegisteringUser := False;
  wasnewuser := True;
  useron := True;
end;

end.
