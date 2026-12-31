unit DefImprt;

{ Lists and imports archive, protocol and modem definitions from text files. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

procedure listdefs(FileName, Heading: String; var Count: Integer);
procedure setdef(Kind: Byte; Key, Setting: String);
procedure readdef(FileName, Heading: String; Index: Integer; Kind: Byte; var Found: Boolean);

implementation

uses
  AUTOMSG, Common;

{ List defs and update abort. }
procedure listdefs(FileName, Heading: String; var Count: Integer);
var
  F: Text;  { File opened using Config.DataPath }
  Line: String;  { Line from ltrim }
begin
  Count := 0;
  abort := False;
  nl;
  Assign(F, Config.DataPath + FileName);
  OpenFile(F, -1, 0);
  if IOResult = 0 then
  begin
    while (not Eof(F)) and (not abort) do
    begin
      ReadLn(F, Line);
      if allcaps(extractword(Line, 1)) = Heading then
      begin
        Delete(Line, 1, Length(extractword(Line, 1)));
        Line := ltrim(Line);
        Inc(Count);
        sprompt(mln('`07(`0B' + cstrl(Count) + '`07) ' + Line, 38));
        if Odd(Count) then sprompt('  ')
        else nlpause;
      end;
    end;
    Close(F);
  end;
  if Count = 0 then sprint('No definitions in file.')
  else if Odd(Count) then nl;
  nl;
end;

{ Set default and update Setting. }
procedure setdef(Kind: Byte; Key, Setting: String);
var
  I: Integer;
  Speed: String[10];  { Speed from extractword }
begin
  Setting := ltrim(Setting);
  case Kind of
    1:
      if Key = 'ARCHIVE' then Archive.Description := Setting
      else if Key = 'EXTENSION' then Archive.Extension := Setting
      else if Key = 'COMPRESS' then Archive.Compress := Setting
      else if Key = 'DECOMPRESS' then Archive.Decompress := Setting
      else if Key = 'TEST' then Archive.Test := Setting
      else if Key = 'VIEW' then Archive.View := Setting
      else if Key = 'COMMENT' then Archive.Comment := Setting
      else if Key = 'CAPTURE' then Archive.ViewCapture := True
      else if Key = 'SUCCESS' then Archive.Success := value(Setting);
    2:
      if Key = 'PROTOCOL' then
      begin
        for I := 1 to 3 do
        begin
          Protocol.ULCode[I] := '';
          Protocol.DLCode[I] := '';
        end;
        Protocol.Desc := Setting;
      end
      else if Key = 'BATCH' then
      begin
        Protocol.Batch := Setting[1] = 'Y';
        if not Protocol.Batch then
        begin
          Protocol.Bidirec := False;
          Protocol.TempLog := '';
          Protocol.FList := '';
          Protocol.LogPF := 0;
          Protocol.LogPR := 0;
        end;
      end
      else if Key = 'UPLOAD' then Protocol.ULCmd := Setting
      else if Key = 'DOWNLOAD' then Protocol.DLCmd := Setting
      else if Key = 'ENVIRONMENT' then Protocol.EnvCmd := Setting
      else if Key = 'SUCCESS' then Protocol.Success := Setting[1] = 'Y'
      else if Key = 'TEMPLOG' then Protocol.TempLog := Setting
      else if Key = 'FILELIST' then Protocol.FList := Setting
      else if Key = 'LOG_FILE' then Protocol.LogPF := value(Setting)
      else if Key = 'LOG_RESULT' then Protocol.LogPR := value(Setting)
      else if Key = 'BIDIRECT' then Protocol.Bidirec := Setting[1] = 'Y'
      else
      begin
        for I := 1 to 3 do
        begin
          if Key = 'ULCODE' + cstrl(I) then Protocol.ULCode[I] := Setting;
          if Key = 'DLCODE' + cstrl(I) then Protocol.DLCode[I] := Setting;
        end;
      end;
    3:
      if Key = 'MODEM' then
      begin
        for I := 1 to 25 do
          if SysopValues[I] <= 300 then Modem.Code_Connect[I] := 'CONNECT'
          else Modem.Code_Connect[I] := 'CONNECT ' + cstrl(SysopValues[I]);
        Modem.Desc := Setting;
      end
      else if Key = 'SPEED' then Modem.WaitBaud := value(Setting)
      else if Key = 'LOCKED' then Modem.LockedBaud := value(Setting)
      else if Key = 'INIT' then Modem.Init := Setting
      else if Key = 'ANSWER' then Modem.Answer := Setting
      else if Key = 'HANGUP' then Modem.HangUp := Setting
      else if Key = 'OFFHOOK' then Modem.OffHook := Setting
      else if Key = 'OK' then Modem.Code_Ok := Setting
      else if Key = 'ERROR' then Modem.Code_Error := Setting
      else if Key = 'RING' then Modem.Code_Ring := Setting
      else if Key = 'NOCARRIER' then Modem.Code_NoCarrier := Setting
      else if Key = 'DELAY_CMD' then Modem.Delay_Cmd := value(Setting)
      else if Key = 'DELAY_ASW' then Modem.Delay_Answer := value(Setting)
      else if Key = 'DELAY_DTR' then Modem.Delay_DTR := value(Setting)
      else if Key = 'CONNECTARQ' then Modem.Code_Arq := Setting
      else if Key = 'FLAGS' then
      begin
        Modem.Flags := [];
        if Pos('FOSHOT', Setting) > 0 then Modem.Flags := Modem.Flags + [fossilhot];
        if Pos('DTRDROP', Setting) > 0 then Modem.Flags := Modem.Flags + [dtrdrop];
        if Pos('XONXOFF', Setting) > 0 then Modem.Flags := Modem.Flags + [xonxoff];
        if Pos('CTSRTS', Setting) > 0 then Modem.Flags := Modem.Flags + [ctsrts];
      end
      else if Key = 'CONNECT' then
      begin
        Speed := extractword(Setting, 1);
        Delete(Setting, 1, Length(Speed));
        Setting := ltrim(Setting);
        for I := 1 to 25 do
          if value(Speed) = SysopValues[I] then Modem.Code_Connect[I] := Setting;
      end;
  end;
end;

{ Read default using OpenFile. }
procedure readdef(FileName, Heading: String; Index: Integer; Kind: Byte; var Found: Boolean);
var
  F: Text;  { File opened using Config.DataPath }
  Count: Integer;  { Count for readdef }
  Key: String[25];  { Key from allcaps }
  Line: String;  { Line for readdef }
begin
  Count := 0;
  Found := False;
  Assign(F, Config.DataPath + FileName);
  OpenFile(F, -1, 0);
  while (not Eof(F)) and (Count < Index) do
  begin
    ReadLn(F, Line);
    if allcaps(extractword(Line, 1)) = Heading then Inc(Count);
    if Count = Index then
    begin
      Delete(Line, 1, Length(extractword(Line, 1)));
      Key := '';
      setdef(Kind, Heading, Line);
      while (not Eof(F)) and (Key <> Heading) do
      begin
        ReadLn(F, Line);
        Key := allcaps(extractword(Line, 1));
        Delete(Line, 1, Length(Key));
        if Key = Heading then Break
        else if Key = 'NOTE' then
        begin
          if not Found then
          begin
            sprint('`0EAdditional information for setup:');
            nl;
            Found := True;
          end;
          sprint(Line);
        end
        else setdef(Kind, Key, Line);
      end;
      Inc(Count);
      Found := True;
    end;
  end;
  Close(F);
  nl;
  if Found then sprint('`07Importation successful.')
  else sprint('`07Definition not found.');
  pausescr;
end;

end.
