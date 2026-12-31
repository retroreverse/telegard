unit DosFile;

{ DOS directory tools and file-area transfer maintenance. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common, Dos;

procedure dosdir(Path, Mask: String; Details: Boolean);
function existdir(Path: String): Boolean;
procedure getvolume(Drive: Byte; var DriveLabel: String);
procedure purgedir(Path, Mask: String);
function mkpath(Path: String): Boolean;
procedure movetoarea(Entry: FBRec; Ext: FileDescription; SourceArea, TargetArea: Integer; var Moved: Boolean);
function padname(Name: String): String;
function dirline(Entry: SearchRec): String;
procedure credituploader(var Entry: FBRec; Award, OverridePoints: Boolean);
procedure loaddrives;
function drivelabel(Path: String): String;
function exdrv(Path: String): Byte;
function disktype(Path: String): Byte;

implementation

uses
  MSGCTRL, Common3, Fossil, FileCopy, FileUtil, Logon2;

{ Update UserNum and User during credituploader. }
procedure credituploader(var Entry: FBRec; Award, OverridePoints: Boolean);
var
  KBytes, Points: LongInt;  { K bytes and points for credituploader }
  Answer: String[5];  { Answer for credituploader }
  UserNum: Integer;  { Record position for UserFile }
  User: UserRec;  { Data read from UserFile }
begin
  UserNum := searchuser(Entry.Uploader, False);
  if UserNum >= 0 then
  begin
    if UserNum = CurrentUserNum then User := ThisUser
    else
    begin
      OpenFile(UserFile, 64, SizeOf(UserRec));
      Seek(UserFile, UserNum);
      Read(UserFile, User);
      Close(UserFile);
    end;
    KBytes := Entry.Size div 1024;
    if Config.DLCheckType = 2 then Points := filepoints(Entry.Size, Config.ULFPForUser)
    else Points := 0;
    if OverridePoints then
    begin
      Answer := '';
      input(LangStr(906), Answer, 5, 1, 0);
      if Answer <> '' then Points := value(Answer);
    end;
    clearparams;
    setparam(1, sqoutsp(Entry.FileName));
    setparam(2, cstrl(KBytes));
    setparam(3, cstrl(Points));
    setparam(4, aonoff(Points = 1, LangStr(88), LangStr(89)));
    if Award then lprintn(858)
    else lprintn(859);
    if pynq(LangStr(910), Award) then
      if Award then ssm(User.UserID, LangStr(911))
      else ssm(User.UserID, LangStr(912));
    if Award then
    begin
      AdjustUser(User.UserID, PackDelta(0, 0, 1, 0, KBytes, 0, Points));
    end
    else
    begin
      AdjustUser(User.UserID, PackDelta(0, 0, -1, 0, KBytes * -1, 0, Points * -1));
    end;
  end
  else lprintn(896);
end;

{ Drive number, with A = 1. Renegade's ExtractDriveNumber uses the same
  DOS path expansion and conversion from an uppercase drive letter. }
{ Update Path during exdrv. }
function exdrv(Path: String): Byte;
begin
  Path := allcaps(FExpand(Path));
  if Pos(':', Path) < 2 then exdrv := 0
  else exdrv := Ord(Path[Pos(':', Path) - 1]) - 64;
end;

{ Retrieve volume and update DriveLabel. }
procedure getvolume(Drive: Byte; var DriveLabel: String);
var
  Search: SearchRec;  { Working SearchRec record }
  LabelText: String[15];  { Label text from sqoutsp }
begin
  DriveLabel := '';
  FindFirst(Chr(Drive + 65) + ':\*.*', VolumeID, Search);
  if DosError = 0 then
  begin
    LabelText := sqoutsp(Search.Name);
    if Pos('.', LabelText) > 0 then Delete(LabelText, Pos('.', LabelText), 1);
    DriveLabel := LabelText;
  end;
end;

{ Load drives and update Drives.Update. }
procedure loaddrives;
var
  I: Integer;
begin
  for I := 0 to 25 do
  begin
    Drives.DiskType[I] := DriveType(I);
    Drives.DiskLabel[I] := '';
    if (Drives.DiskType[I] = 3) or (Drives.DiskType[I] = 4) then
      getvolume(I, Drives.DiskLabel[I]);
  end;
  Drives.Update := ltime;
end;

{ Update Drive during drivelabel. }
function drivelabel(Path: String): String;
var
  Drive: Byte;  { Drive from exdrv }
begin
  Drive := exdrv(Path) - 1;
  if (Drive <= 25) and (Drive >= 0) then drivelabel := Drives.DiskLabel[Drive]
  else drivelabel := '';
end;

{ Update Drive during disktype. }
function disktype(Path: String): Byte;
var
  Drive: Byte;  { Drive from exdrv }
begin
  Drive := exdrv(Path) - 1;
  if (Drive <= 25) and (Drive >= 0) then disktype := Drives.DiskType[Drive]
  else disktype := 0;
end;

{ Pad the name to the target width. }
function padname(Name: String): String;
begin
  Name := align(Name);
  Name[9] := ' ';
  padname := Name;
end;

{ Update Meridiem during dirline. }
function dirline(Entry: SearchRec): String;
var
  Reserved: Word; { present in the original stack frame }
  Meridiem: Char;  { Meridiem for dirline }
  S: String;
  Stamp: DateTime;  { Stamp for dirline }
begin
  S := Entry.Name;
  if Entry.Attr and Directory = Directory then S := mln(S, 13) + '<DIR>   '
  else S := padname(S) + '  ' + mnr(Entry.Size, 7);
  UnpackTime(Entry.Time, Stamp);
  if Stamp.Hour < 13 then Meridiem := 'a'
  else
  begin
    Meridiem := 'p';
    Dec(Stamp.Hour, 12);
  end;
  S := S + '  ' + mnr(Stamp.Month, 2) + '/' + zeropad(Stamp.Day, 2) +
    '/' + zeropad(Stamp.Year - 1900, 2) + '  ' + mnr(Stamp.Hour, 2) +
    ':' + zeropad(Stamp.Min, 2) + Meridiem;
  dirline := S;
end;

{ Update abort and Path during dosdir. }
procedure dosdir(Path, Mask: String; Details: Boolean);
var
  Found, Empty: Boolean;  { Found and empty flag for dosdir }
  Columns, Count: Integer;  { Columns and count for dosdir }
  Line: String;  { Line for dosdir }
  SavedPause: Byte;  { Saved pause for dosdir }
  Entry: SearchRec;  { Working SearchRec record }
begin
  abort := False;
  Path := bslash(True, Path) + Mask;
  SavedPause := pausemode;
  pausemode := 3;
  Line := '';
  Columns := 0;
  Count := 0;
  Empty := True;
  FindFirst(Path, AnyFile, Entry);
  Found := DosError = 0;
  setc(7);
  while Found and not abort do
  begin
    if (Entry.Attr and Directory <> Directory) or aacs(CurrentFileArea.SysopACS) then
      if Entry.Attr and VolumeID <> VolumeID then
        if (Entry.Attr and Hidden <> Hidden) or so then
          if ((Entry.Attr and Hidden = Hidden) and (Entry.Attr and Directory <> Directory)) or
             (Entry.Attr and Hidden <> Hidden) then
          begin
            Empty := False;
            if Details then print(dirline(Entry))
            else
            begin
              Inc(Columns);
              if Entry.Attr and Directory = Directory then
                Line := Line + mln('[' + Entry.Name + ']', 14)
              else Line := Line + padname(Entry.Name) + '  ';
              if Columns <> 5 then Line := Line + '  '
              else
              begin
                print(Line);
                Line := '';
                Columns := 0;
              end;
            end;
            Inc(Count);
          end;
    FindNext(Entry);
    Found := DosError = 0;
  end;
  if not Found and ((Columns >= 1) and (Columns <= 5)) then print(Line);
  clearparams;
  setparam(1, cstrl(Count));
  setparam(2, aonoff(Count = 1, LangStr(90), LangStr(91)));
  if Empty then lprintacr(LangStr(750))
  else lprintacr(LangStr(749));
  pausemode := SavedPause;
end;

{ Update Path during purgedir. }
procedure purgedir(Path, Mask: String);
var
  Entry: SearchRec;  { Working SearchRec record }
begin
  Path := FExpand(Path);
  FindFirst(Path + Mask, $27, Entry);
  while DosError = 0 do
  begin
    kill(Path + Entry.Name);
    FindNext(Entry);
  end;
end;

{ Update Failed and Rest during mkpath. }
function mkpath(Path: String): Boolean;
var
  SavedDriveDir, SavedDir, Rest, BuiltPath: String;  { Saved drive directory, saved directory, rest and built path for mkpath }
  Failed: Boolean;  { Failed flag for mkpath }

  { Remove the trailing directory separator. }
  function WithoutFinalSlash(S: String): String;
  begin
    if (Length(S) > 1) and (S[Length(S)] = '\') then
      WithoutFinalSlash := Copy(S, 1, Length(S) - 1)
    else WithoutFinalSlash := S;
  end;

  { Update Failed for mkpath. }
  procedure ReportError(S: String);
  begin
    WriteLn(S + BuiltPath);
    Failed := True;
  end;

begin
  if (WithoutFinalSlash(Path) = '') or (exdrv(Path) = 0) then
    Failed := True
  else
  begin
    Failed := False;
    GetDir(exdrv(Path), SavedDriveDir);
    GetDir(0, SavedDir);
    ChDir(WithoutFinalSlash(Path));
    if IOResult > 0 then
    begin
      Rest := Path;
      BuiltPath := '';
      while (Length(Rest) > 0) and not Failed do
      begin
        if Pos('\', Rest) > 0 then
        begin
          BuiltPath := BuiltPath + Copy(Rest, 1, Pos('\', Rest) - 1);
          Delete(Rest, 1, Pos('\', Rest));
        end
        else
        begin
          BuiltPath := BuiltPath + Rest;
          Rest := '';
        end;
        ChDir(BuiltPath);
        case IOResult of
          0: BuiltPath := BuiltPath + '\';
          3:
            begin
              MkDir(BuiltPath);
              case IOResult of
                0:
                  begin
                    {$I+} ChDir(BuiltPath); {$I-}
                    BuiltPath := BuiltPath + '\';
                  end;
                3: ReportError('Unable to create directory - ');
                5: ReportError('File exists under same name - ');
              end;
            end;
          15: ReportError('Unavailable drive - ');
        end;
      end;
      if not Failed then
      begin
        {$I+} WriteLn('Created directory - ', Path); {$I-}
      end;
    end;
    {$I+}
    if not Failed then ChDir(SavedDriveDir);
    ChDir(SavedDir);
    {$I-}
  end;
  mkpath := not Failed;
end;

{ Return Exists after calling GetDir. }
function existdir(Path: String): Boolean;
var
  SavedDir: String;  { Saved directory for existdir }
  Entry: SearchRec;  { Working SearchRec record }
  Exists: Boolean;  { Exists from exist }
begin
  Path := bslash(False, FExpand(Path));
  if (Length(Path) = 2) and (Path[2] = ':') then
  begin
    GetDir(0, SavedDir);
    {$I+} ChDir(Path); {$I-}
    Exists := IOResult = 0;
    {$I+} ChDir(SavedDir); {$I-}
  end
  else
  begin
    Exists := exist(Path);
    if Exists then
    begin
      FindFirst(Path, AnyFile, Entry);
      Exists := (Entry.Attr and Directory = Directory) and (DosError = 0);
    end;
  end;
  existdir := Exists;
end;

{ Move toarea and update Moved. }
procedure movetoarea(Entry: FBRec; Ext: FileDescription; SourceArea, TargetArea: Integer; var Moved: Boolean);
var
  I, OldArea: Integer;  { I and old area for movetoarea }
  SourcePath, DestPath: String;  { Source path and dest path for movetoarea }
  ReadOnly, NoSpace: Boolean;  { Read only and no space flag for movetoarea }
begin
  Moved := False;
  ReadOnly := fbcdrom in CurrentFileArea.FStatus;
  SourcePath := sqoutsp(CurrentFileArea.Path + Entry.FileName);
  OldArea := CurrentFileAreaNum;
  if OldArea = TargetArea then lprintn(756)
  else
  begin
    changefileboard(TargetArea);
    if CurrentFileAreaNum <> TargetArea then lprintn(757)
    else
    begin
      fiscan(CurrentFileAreaNum);
      if not ReadOnly then ReadOnly := fbcdrom in CurrentFileArea.FStatus;
      DestPath := sqoutsp(CurrentFileArea.Path + Entry.FileName);
      clearparams;
      setparam(1, sqoutsp(Entry.FileName));
      lprintn(751);
      Moved := True;
      NoSpace := False;
      if ReadOnly then lprintn(755)
      else if SourcePath = DestPath then lprintn(756)
      else if exist(SourcePath) then MoveFile(Moved, NoSpace, True, SourcePath, DestPath)
      else Moved := True;
      if not Moved then
        if NoSpace then
        begin
          lprintn(757);
          syslog('Not enough space to move file "' + SourcePath + '"!');
        end
        else
        begin
          lprintn(754);
          syslog('Unable to move file "' + SourcePath + '"!');
        end
      else
      begin
        for I := 1 to 5 do Ext[I].NextLink := -1;
        Entry.Extended := -1;
        savefdesc(Entry, Ext);
        OpenFile(FileBase, 65, SizeOf(FBRec));
        {$I+}
        Seek(FileBase, FileSize(FileBase));
        Write(FileBase, Entry);
        Close(FileBase);
        {$I-}
        AddFileIdx(Entry.FileName, TargetArea);
      end;
      fiscan(OldArea);
      if Moved then
      begin
        deleteff(SourceArea);
        AddFileIdx(Entry.FileName, TargetArea);
      end;
    end;
  end;
end;

end.
