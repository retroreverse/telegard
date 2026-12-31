unit SysOpLog;

{ Resident unit RES07.  SysOp log output.  Telegard 2.5 kept the log open in
  COMMON (sl1/sysoplog/opensysopf); 3.01 appends each line to a holding file
  CONFIGDIR\SYSOP.LOG and later flushes it into the LOGS path, the user's
  separate log and the printer, according to Config.slogtype. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses
  Common;

procedure PrintLine(s: String);
procedure WriteSysOpLog(s: String);
procedure WriteLogHeader(var f: Text; s: String);
procedure OpenSysOpLog;

const
  EMSI_IRQ: String = '**EMSI_IRQ8E08';
  EMSI_ACK: String = '**EMSI_ACKA490';
  EMSI_NAK: String = '**EMSI_NAKEEC3';
  EMSI_IIR: String = '**EMSI_IIR61E2';

implementation

{ Print line. }
procedure PrintLine(s: String);
var f: Text;  { Text stream for PrintLine }
begin
  case Config.printerport of
    1: Assign(f, 'LPT1');
    2: Assign(f, 'LPT2');
    3: Assign(f, 'LPT3');
  end;
  Rewrite(f);
  Writeln(f, s);
  Close(f);
  InOutRes := 0;
end;

{ Write sys op log using SYSOP.LOG. }
procedure WriteSysOpLog(s: String);
var f: Text;  { File opened using ConfigDir }
begin
  if (slogging) then begin
    Assign(f, ConfigDir + '\SYSOP.LOG');
    FileMode := 2;
    Append(f);
    if (IOResult = 2) then Rewrite(f);
    if (Config.stripclog) then s := stripcolor(s);
    Writeln(f, s);
    Close(f);
  end;
end;

{$I+}

{ Write log header. }
procedure WriteLogHeader(var f: Text; s: String);
var l: Byte;  { Size of s }
begin
  l := Length(s);
  Writeln(f, '  _' + replicate('_', l) + '__');
  Writeln(f, ' / ' + replicate(' ', l) + '  \');
  Writeln(f, '/  ' + s + '   /');
  Writeln(f, ' \_' + replicate('_', l) + '_/');
  Writeln(f, '');
end;

{ Open sys op log using SYSOP.LOG. }
procedure OpenSysOpLog;
var sysopf, sysopf1, f: Text;  { Text stream for OpenSysOpLog }
    sep: Boolean;  { Sep flag for OpenSysOpLog }
    s: String;
begin
  Assign(sysopf, Config.logspath + 'SYSOP.LOG');
  {$I-} Append(sysopf); {$I+}
  if (IOResult = 2) then begin
    Rewrite(sysopf);
    WriteLogHeader(sysopf, 'SysOp Log for ' + date + ':');
  end;
  sep := False;
  if (slogseparate in ThisUser.status) then begin
    Assign(sysopf1, Config.logspath + cstr(ThisUser.userID) + '.LOG');
    {$I-} Append(sysopf1); {$I+}
    case IOResult of
      2: begin
           Rewrite(sysopf1);
           WriteLogHeader(sysopf1, 'Separate Log for ' + ThisUser.name + ':');
           sep := True;
         end;
      0: sep := True;
    end;
  end;
  Assign(f, ConfigDir + '\SYSOP.LOG');
  FileMode := 2;
  OpenFile(f, -1, 0);
  if (IOResult = 0) then begin
    while not Eof(f) do begin
      Readln(f, s);
      if (Config.slogtype <> 1) then Writeln(sysopf, s);
      if (sep) then Writeln(sysopf1, s);
      if (Config.slogtype <> 0) then begin
        if (not Config.stripclog) then s := stripcolor(s);
        PrintLine(s);
      end;
    end;
    Close(f);
    Erase(f);
  end;
  Close(sysopf);
  if (sep) then Close(sysopf1);
end;

end.
