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

procedure credituploader(var Entry: FBRec; Award, OverridePoints: Boolean);
var
  KBytes, Points: LongInt;
  Answer: String[5];
  UserNum: Integer;
  User: UserRec;
begin
  UserNum := searchuser(Entry.Uploader, False);
  if UserNum >= 0 then
  begin
    if UserNum = CurrentUserNum then User := ThisUser
    else
    begin
      OpenFile(UserFile, $40, SizeOf(UserRec));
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
      input(LangStr($38A), Answer, 5, 1, 0);
      if Answer <> '' then Points := value(Answer);
    end;
    clearparams;
    setparam(1, sqoutsp(Entry.FileName));
    setparam(2, cstrl(KBytes));
    setparam(3, cstrl(Points));
    setparam(4, aonoff(Points = 1, LangStr($58), LangStr($59)));
    if Award then lprintn($35A)
    else lprintn($35B);
    if pynq(LangStr($38E), Award) then
      if Award then ssm(User.UserID, LangStr($38F))
      else ssm(User.UserID, LangStr($390));
    if Award then
    begin
      AdjustUser(User.UserID, PackDelta(0, 0, 1, 0, KBytes, 0, Points));
    end
    else
    begin
      AdjustUser(User.UserID, PackDelta(0, 0, -1, 0, KBytes * -1, 0, Points * -1));
    end;
  end
  else lprintn($380);
end;

{ Drive number, with A = 1. Renegade's ExtractDriveNumber uses the same
  DOS path expansion and conversion from an uppercase drive letter. }
function exdrv(Path: String): Byte;
begin
  Path := allcaps(FExpand(Path));
  if Pos(':', Path) < 2 then exdrv := 0
  else exdrv := Ord(Path[Pos(':', Path) - 1]) - 64;
end;

procedure getvolume(Drive: Byte; var DriveLabel: String);
var
  Search: SearchRec;
  LabelText: String[15];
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

function drivelabel(Path: String): String;
var
  Drive: Byte;
begin
  Drive := exdrv(Path) - 1;
  if (Drive <= 25) and (Drive >= 0) then drivelabel := Drives.DiskLabel[Drive]
  else drivelabel := '';
end;

function disktype(Path: String): Byte;
var
  Drive: Byte;
begin
  Drive := exdrv(Path) - 1;
  if (Drive <= 25) and (Drive >= 0) then disktype := Drives.DiskType[Drive]
  else disktype := 0;
end;

function padname(Name: String): String;
begin
  Name := align(Name);
  Name[9] := ' ';
  padname := Name;
end;

function dirline(Entry: SearchRec): String;
var
  Reserved: Word; { present in the original stack frame }
  Meridiem: Char;
  S: String;
  Stamp: DateTime;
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

procedure dosdir(Path, Mask: String; Details: Boolean);
var
  Found, Empty: Boolean;
  Columns, Count: Integer;
  Line: String;
  SavedPause: Byte;
  Entry: SearchRec;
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
  setparam(2, aonoff(Count = 1, LangStr($5A), LangStr($5B)));
  if Empty then lprintacr(LangStr($2EE))
  else lprintacr(LangStr($2ED));
  pausemode := SavedPause;
end;

procedure purgedir(Path, Mask: String);
var
  Entry: SearchRec;
begin
  Path := FExpand(Path);
  FindFirst(Path + Mask, $27, Entry);
  while DosError = 0 do
  begin
    kill(Path + Entry.Name);
    FindNext(Entry);
  end;
end;

function mkpath(Path: String): Boolean;
var
  SavedDriveDir, SavedDir, Rest, BuiltPath: String;
  Failed: Boolean;

  function WithoutFinalSlash(S: String): String;
  begin
    if (Length(S) > 1) and (S[Length(S)] = '\') then
      WithoutFinalSlash := Copy(S, 1, Length(S) - 1)
    else WithoutFinalSlash := S;
  end;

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

function existdir(Path: String): Boolean;
var
  SavedDir: String;
  Entry: SearchRec;
  Exists: Boolean;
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

procedure movetoarea(Entry: FBRec; Ext: FileDescription; SourceArea, TargetArea: Integer; var Moved: Boolean);
var
  I, OldArea: Integer;
  SourcePath, DestPath: String;
  ReadOnly, NoSpace: Boolean;
begin
  Moved := False;
  ReadOnly := fbcdrom in CurrentFileArea.FStatus;
  SourcePath := sqoutsp(CurrentFileArea.Path + Entry.FileName);
  OldArea := CurrentFileAreaNum;
  if OldArea = TargetArea then lprintn($2F4)
  else
  begin
    changefileboard(TargetArea);
    if CurrentFileAreaNum <> TargetArea then lprintn($2F5)
    else
    begin
      fiscan(CurrentFileAreaNum);
      if not ReadOnly then ReadOnly := fbcdrom in CurrentFileArea.FStatus;
      DestPath := sqoutsp(CurrentFileArea.Path + Entry.FileName);
      clearparams;
      setparam(1, sqoutsp(Entry.FileName));
      lprintn($2EF);
      Moved := True;
      NoSpace := False;
      if ReadOnly then lprintn($2F3)
      else if SourcePath = DestPath then lprintn($2F4)
      else if exist(SourcePath) then MoveFile(Moved, NoSpace, True, SourcePath, DestPath)
      else Moved := True;
      if not Moved then
        if NoSpace then
        begin
          lprintn($2F5);
          syslog('Not enough space to move file "' + SourcePath + '"!');
        end
        else
        begin
          lprintn($2F2);
          syslog('Unable to move file "' + SourcePath + '"!');
        end
      else
      begin
        for I := 1 to 5 do Ext[I].NextLink := -1;
        Entry.Extended := -1;
        savefdesc(Entry, Ext);
        OpenFile(FileBase, $41, SizeOf(FBRec));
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
