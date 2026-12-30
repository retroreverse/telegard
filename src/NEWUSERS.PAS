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

function samephone(Phone, OtherData, OtherVoice: String): Boolean;
begin
  samephone := (((Phone = OtherData) or (Phone = OtherVoice)) and
    (Phone <> '000-000-0000') and (Phone <> '')) and (Phone <> 'N/A');
end;

procedure newuser;
const
  { The retail reader uses these offsets in the 3.01 user record. }
  UserLineLen = $1C4;
  UserPageLen = $1C5;
  UserReserved2 = $1C8;
type
  TUserBytes = array[0..SizeOf(UserRec) - 1] of Byte;
var
  Key: Char;
  I: Integer;
  SavedUser: UserRec;
  Duplicate, Done: Boolean;
begin
  RegisteringUser := True;
  sl1('`0C *** `0BNew User`0C ***');
  printf('NEWUSER');
  if pynq(LangStr($6E), True) then printf('NEWUSER1')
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
      lprintn($6F);
      twocol('A', LangStr($71), True, 'N', LangStr($7E), True);
      twocol('B', LangStr($72), Config.AllowAlias, 'O', LangStr($7F), True);
      twocol('C', LangStr($73), True, 'P', LangStr($80), True);
      twocol('D', LangStr($74), Config.MailAddress, 'Q', LangStr($81), Config.Language = '');
      twocol('E', LangStr($75), True, 'R', LangStr($82), Config.FSE = 0);
      twocol('F', LangStr($76), Config.MailAddress, 'S', LangStr($83), Config.DateFmt = 0);
      twocol('G', LangStr($77), Config.DataPh, 'T', LangStr($84), Config.Pause = 0);
      twocol('H', LangStr($78), Config.VoicePh, 'U', LangStr($85), Config.ClrScr = 0);
      twocol('I', LangStr($79), Config.DOB, 'V', LangStr($86), Config.FlInput = 0);
      twocol('J', LangStr($7A), Config.Gender, 'W', LangStr($87), Config.Hotkeys = 0);
      twocol('K', LangStr($7B), True, 'X', LangStr($88), True);
      twocol('L', LangStr($7C), True, ' ', '', False);
      twocol('M', LangStr($7D), True, ' ', '', False);
      lpromptn($70);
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
    lpromptn($89);
    inchistory(19, 1);
    OpenFile(UserFile, $12, SizeOf(UserRec));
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
    lprintn($8A);
    if Config.ScanPhone then
    begin
      lprintn($8B);
      OpenFile(UserFile, $40, SizeOf(UserRec));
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
      if Duplicate then lprintn($8C);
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
