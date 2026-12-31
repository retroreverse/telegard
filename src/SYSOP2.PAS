unit Sysop2;

{ System Configuration and System Manager menus. The configuration menu
  follows the Telegard 2.5 SYSOP2 ChangeStuff dispatcher. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

procedure changestuff(Configuration: Boolean);
procedure configmenu;
procedure managermenu;

implementation

uses
  NODEEDIT, Common, Sysop21, SysopCfg, SYSOP3, SYSOP8, SYSOP7, SYSOP10,
  GROUPED, SYSOP9, SYSOP6, ARCEDIT, SYSOP1, LANGEDIT, Misc1;

{ Change stuff using VOTES.TXT. }
procedure changestuff(Configuration: Boolean);
var
  Key: Char;  { Key for changestuff }
begin
  repeat
    if Configuration then
    begin
      sysophead('System Configuration');
      keyprompt(30, 11, 'AModem Setup', 'YSysOp Macros');
      keyprompt(30, 11, 'BBS Site Information', '1Time Limits');
      keyprompt(30, 11, 'File System', '2Call Limits');
      keyprompt(30, 11, 'Hardware', '3Post/Call Ratios');
      keyprompt(30, 11, 'Login', '4UL/DL Ratios (files)');
      keyprompt(30, 11, 'Message System', '5UL/DL Ratios (KB)');
      keyprompt(30, 11, 'Newusers', '6Daily DL (files)');
      keyprompt(30, 11, 'Offline Mail', '7Daily DL (KB)');
      keyprompt(30, 11, 'Paths', '8Timebank Storage');
      keyprompt(30, 11, 'SysOp Chat/Paging', '9Timebank Deposits');
      keyprompt(30, 11, 'Validation Levels', '0Timebank Withdrawals');
      keyprompt(30, 11, 'Waiting for Callers', '*System Manager');
      keyprompt(30, 11, 'XExternal Utilities', '');
      getselection(Key, 'QABFHLMNOPVWXYS1234567890*');
      case Key of
        'A': pomodem(False);
        'B': pogenvar;
        'W': powfc;
        'X': poutil;
        'F': pofilesconfig;
        'H': pohardware;
        'L': pologin;
        'M': pofido;
        'N': ponewauto;
        'O': poqwk;
        'P': pofile;
        'S': pochat;
        'V': poslsettings;
        'Y': pomacros;
        '1': getsecrange('Daily time limits', Config.timeallow);
        '2': getbyterange('Daily call limits', Config.callallow);
        '3': getbyterange('Post/Call Ratios (1 post for every # calls)', Config.postratio);
        '4': getbyterange('UL/DL Ratios (# files DL for 1 UL)', Config.dlratio);
        '5': getsecrange('UL/DL Ratios (#k DL for 1k UL)', Config.dlkratio);
        '6': getbyterange('Daily download limit (# files)', Config.dailyratio);
        '7': getsecrange('Daily download limit (#k)', Config.dailykratio);
        '8': getsecrange('Timebank storage limits', Config.timebankmax);
        '9': getbyterange('Timebank deposit limits', Config.timedeposit);
        '0': getbyterange('Timebank withdrawl limits', Config.timewithdraw);
        '*': Configuration := not Configuration;
      end;
    end
    else
    begin
      sysophead('System Manager');
      keyprompt(30, 11, 'Archive Manager', '');
      keyprompt(30, 11, 'Event Manager', '');
      keyprompt(30, 11, 'File Area Manager', '');
      keyprompt(30, 11, 'Group Manager', '');
      keyprompt(30, 11, 'Language Manager', '');
      keyprompt(30, 11, 'Message Area Manager', '');
      keyprompt(30, 11, 'Node Manager', '');
      keyprompt(30, 11, 'Protocol Manager', '');
      keyprompt(30, 11, 'User Manager', '');
      keyprompt(30, 11, 'Voting Question Manager', '');
      keyprompt(30, 11, 'WVoting Results', '');
      keyprompt(30, 11, '#Menu Manager', '');
      keyprompt(30, 11, '*System Configuration', '');
      getselection(Key, 'QAGEFLM#PUVWN*');
      case Key of
        'U': uedit1;
        'M': boardedit;
        '#': menu_edit;
        'V': initvotes;
        'G': groupedit;
        'F': dlboardedit;
        'E': eventedit;
        'A': poarcconfig;
        'P': exproedit;
        'L': languageedit;
        'N':
          if Config.multinode then nodeeditor
          else pausemsg('System is not a multinode system.');
        'W':
          begin
            if pynq('`0CDo you want to re-output VOTES.TXT? [~&Y]: `0B', False) then
              voteprint;
            if pynq('`0CDo you want to see VOTES.TXT? [~&Y]: `0B', False) then
            begin
              printfile(Config.DataPath + 'VOTES.TXT');
              pausemsg('');
            end;
          end;
        '*': Configuration := not Configuration;
      end;
    end;
  until (Key = 'Q') or HangUp;
  OpenFile(ConfigFile, 17, SizeOf(ConfigRec));
  Write(ConfigFile, Config);
  Close(ConfigFile);
end;

{ Call changestuff from managermenu. }
procedure managermenu;
begin
  changestuff(False);
end;

{ Call changestuff from configmenu. }
procedure configmenu;
begin
  changestuff(True);
end;

end.
