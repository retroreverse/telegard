{ File status editing and archive tests. }
unit FILETEST;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

procedure editfiles;
procedure testfiles;

implementation

uses
  SYSOP2, Common, Common3, FileUtil, FileTag, ArcView, Logon2, DosFile,
  Dos, File1, TimeJunk;

{ Edit files using gfn. }
procedure editfiles;
type
  PInteger = ^Integer;
var
  Answer, OriginalName, SavedName, Filter: String[20];  { Answer, original name, saved name and filter for editfiles }
  OldPath, NewPath: String;  { Old path and new path for editfiles }
  DataFile: File;  { File opened using OldPath }
  Entry: FBRec;  { Data read from FileBase }
  Description: FileDescription;  { Description for editfiles }
  UserNum, Index, Count: Integer;  { User number, index and count for editfiles }
  Passed, Deleted, Changed, Done, Stop: Boolean;  { Passed, deleted, changed, done and stop flag for editfiles }
  Key, Choice: Char;  { Key and choice for editfiles }
  Number: LongInt;  { Number from FileSize }
  Stamp: DateTime;  { Stamp for editfiles }
  DecodedStamp: DateTimeRec;  { Working DateTimeRec record }
  User: UserRec;  { Data read from UserFile }

  { Toggle status using Include. }
  procedure ToggleStatus(Flag: FBStat);
  begin
    if Flag in Entry.FileStatus then Exclude(Entry.FileStatus, Flag)
    else Include(Entry.FileStatus, Flag);
  end;

begin
  lil := 0;
  gfn(Filter, LangStr(835));
  abort := False;
  fiscan(CurrentFileAreaNum);
  OpenFile(FileBase, 64, SizeOf(FBRec));
  Count := FileSize(FileBase);
  Close(FileBase);
  Index := 0;
  Stop := False;
  if Count = 0 then lprintn(843)
  else
    while not Stop and not HangUp do
    begin
      OpenFile(FileBase, 64, SizeOf(FBRec));
      Seek(FileBase, Index);
      Read(FileBase, Entry);
      Close(FileBase);
      if filematch(Entry, Description, Filter, '', 2) then
      begin
        loadfdesc(Entry, Description);
        Done := False;
        Key := ' ';
        while not Done and not HangUp do
        begin
          if Key <> '?' then
          begin
            nl;
            showfile(Entry, Description, True);
          end;
          lpromptn(842);
          onek(Key, 'Q?123456789' + LangStr(841) + #13);
          if Key = #13 then Done := True
          else if LangChar(841, 8) = Key then
          begin
            Stop := True;
            Done := True;
          end
          else if Key = '?' then
          begin
            lprintn(836);
            lprintn(837);
            lprintn(838);
            lprintn(839);
            lprintn(840);
          end
          else if Key = '1' then
          begin
            nl;
            Answer := '';
            SavedName := Entry.FileName;
            inputset(LangStr(846), Answer, 12,
              ['!', '#', '$', '%', '&', '(', ')', '-', '.', '0'..'9', '@'..'Z', '^', '_', '{', '}', '~']);
            if Answer <> '' then
            begin
              Answer := align(Answer);
              if FindFileIdx(Answer, False) < 0 then
              begin
                OldPath := CurrentFileArea.Path + sqoutsp(Entry.FileName);
                NewPath := CurrentFileArea.Path + sqoutsp(Answer);
                if not (Offline in Entry.FileStatus) and exist(OldPath) then
                begin
                  Assign(DataFile, OldPath);
                  Rename(DataFile, NewPath);
                  if IOResult <> 0 then lprintn(847)
                  else Entry.FileName := Answer;
                end
                else Entry.FileName := Answer;
              end;
              if Answer = Entry.FileName then
              begin
                initdesc(Entry, Description);
                DeleteFileIdx(SavedName);
                AddFileIdx(Entry.FileName, CurrentFileAreaNum);
              end;
            end;
          end
          else if Key = '2' then fileinfo(Entry, Description, True)
          else if Key = '3' then
          begin
            if not (Offline in Entry.FileStatus) then
            begin
              if pynq(LangStr(848), True) then
              begin
                Assign(DataFile, sqoutsp(CurrentFileArea.Path + Entry.FileName));
                OpenFile(DataFile, 64, 1);
                if IOResult = 0 then
                begin
                  GetFTime(DataFile, Number);
                  UnpackTime(Number, Stamp);
                  Move(Stamp, DecodedStamp, SizeOf(Stamp));
                  Entry.FileDate := COMMON.dt2unix(DecodedStamp);
                  Close(DataFile);
                end
                else lprintn(849);
              end
              else inputdatetime(LangStr(850), Entry.FileDate, True, False);
            end
            else
            begin
              lprintn(845);
              Key := '?';
            end;
          end
          else if Key = '4' then
          begin
            if not (Offline in Entry.FileStatus) then
            begin
              if pynq(LangStr(851), True) then
              begin
                Assign(DataFile, sqoutsp(CurrentFileArea.Path + Entry.FileName));
                OpenFile(DataFile, 64, 1);
                if IOResult = 0 then
                begin
                  Number := FileSize(DataFile);
                  Entry.Size := Number;
                  Close(DataFile);
                end
                else lprintn(849);
              end
              else
              begin
                lpromptn(852);
                onek(Choice, #13 + LangStr(853));
                if LangChar(853, 1) = Choice then
                begin
                  if inlq(LangStr(854), Number, 0, $3FFF80) then Entry.Size := Number;
                end
                else if LangChar(853, 2) = Choice then
                  if inlq(LangStr(855), Number, 0, $FFF) then Entry.Size := Number * 1024;
              end;
            end
            else
            begin
              lprintn(844);
              Key := '?';
            end;
          end
          else if Key = '5' then
          begin
            if pynq(LangStr(856), True) then Entry.FilePoints := filepoints(Entry.Size, Config.ULFPForFile)
            else inw(LangStr(857), PInteger(@Entry.FilePoints)^, 0, -1);
          end
          else if Key = '6' then
            repeat
              lprint(LangStr(860) + Entry.Uploader);
              lprint(LangStr(861) + unix2ufmt(Entry.ULDate));
              lpromptn(862);
              onek(Choice, LangStr(863) + #13);
              if Choice <> #13 then nl;
              if LangChar(863, 1) = Choice then
              begin
                Answer := Entry.Uploader;
                input(LangStr(864), Answer, 36, 3, 0);
                if finduser(Answer) > -1 then Entry.Uploader := Answer
                else if pynq(LangStr(865), True) then Entry.Uploader := Answer;
              end
              else if LangChar(863, 2) = Choice then
                inputdatetime(LangStr(866), Entry.ULDate, True, False);
            until HangUp or (LangChar($35F, 3) = Choice)
          else if Key = '7' then
            repeat
              lprint(LangStr(867) + cstrl(Entry.Downloads) + ' ' +
                aonoff(Entry.Downloads = 1, LangStr(92), LangStr(93)));
              lprint(LangStr(868) + unix2ufmt(Entry.DLDate));
              lpromptn(869);
              onek(Choice, LangStr(870) + #13);
              if Choice <> #13 then nl;
              if LangChar(870, 1) = Choice then
                inw(LangStr(871), PInteger(@Entry.Downloads)^, 0, -1)
              else if LangChar(870, 2) = Choice then
                inputdatetime(LangStr(872), Entry.DLDate, True, False);
            until HangUp or (LangChar($366, 3) = Choice)
          else if Key = '8' then
            repeat
              lprint(LangStr(873) + fstatus(Entry));
              lpromptn(874);
              onek(Choice, LangStr(878) + #13);
              if LangChar(878, 7) = Choice then
              begin
                lprintn(875);
                lprintn(876);
                lprintn(877);
              end
              else if LangChar(878, 1) = Choice then ToggleStatus(Available)
              else if LangChar(878, 2) = Choice then ToggleStatus(FreeDL)
              else if LangChar(878, 3) = Choice then ToggleStatus(Hatch)
              else if LangChar(878, 4) = Choice then ToggleStatus(Offline)
              else if LangChar(878, 5) = Choice then ToggleStatus(NoTime)
              else if LangChar(878, 6) = Choice then
                if pynq(LangStr(879), False) then ToggleStatus(Validated)
                else lprintn(880);
            until HangUp or (LangChar($36E, 8) = Choice)
          else if Key = '9' then
          begin
            nl;
            filepassword(Entry, Changed);
          end
          else if LangChar(841, 9) = Key then
          begin
            if Index = 0 then lprintn(899)
            else Done := True;
          end
          else if LangChar(841, 1) = Key then
          begin
            abort := False;
            viewarc(sqoutsp(CurrentFileArea.Path + Entry.FileName));
            abort := False;
          end
          else if LangChar(841, 2) = Key then
          begin
            setparam(1, sqoutsp(Entry.FileName));
            if not (fbcdrom in CurrentFileArea.FStatus) then
            begin
              if exist(CurrentFileArea.Path + sqoutsp(Entry.FileName)) then
              begin
                if pynq(LangStr(897), True) then
                  kill(CurrentFileArea.Path + sqoutsp(Entry.FileName));
              end
              else lprintn(834);
            end;
            if pynq(LangStr(898), True) then
            begin
              deleteff(Index);
              Dec(Index);
              Dec(Count);
              Done := True;
            end
            else Key := '!';
            if pynq(LangStr(895), False) then
            begin
              UserNum := searchuser(Entry.Uploader, False);
              if UserNum >= 0 then credituploader(Entry, False, False)
              else lprintn(896);
            end;
          end
          else if LangChar(841, 3) = Key then
          begin
            nl;
            lpromptn(691);
            getdiz(CurrentFileArea.Path, Entry, Description, False, Changed);
          end
          else if LangChar(841, 4) = Key then
          begin
            repeat
              Answer := '';
              inputmain(LangStr(886), Answer,
                ['0'..'9', LangChar(887, 1), LangChar(887, 2)], 0, 5, 1, 0);
              if Answer = '' then Answer := LangChar(887, 2);
              if Answer = LangChar(887, 1) then fbaselist(False);
            until (HangUp or (Answer = LangChar($377, 2))) or
              ((value(Answer) >= 0) and isdigit(Answer[1]));
            if not HangUp and (Answer <> LangChar($377, 2)) then
            begin
              UserNum := cfbase(False, value(Answer));
              if (UserNum >= 0) and (UserNum < maxulb) then
              begin
                movetoarea(Entry, Description, Index, UserNum, Done);
                if Done then
                begin
                  Dec(Index);
                  Dec(Count);
                end;
              end
              else lprintn(888);
            end;
          end
          else if LangChar(841, 5) = Key then
          begin
            if Config.VirusScanner <> '' then
            begin
              lpromptn(681);
              virusscan(Passed, sqoutsp(CurrentFileArea.Path + Entry.FileName));
              SavedName := Entry.FileName;
              checktestinfo(Entry, Description, Passed);
              if Passed then
              begin
                lprintn(682);
                Entry.FileStatus := Entry.FileStatus + [Available];
              end
              else
              begin
                lprintn(683);
                syslog('File "' + Entry.FileName + '" failed virus scan.');
                Entry.FileStatus := Entry.FileStatus - [Available];
              end;
              if SavedName <> Entry.FileName then
              begin
                DeleteFileIdx(SavedName);
                AddFileIdx(Entry.FileName, CurrentFileAreaNum);
              end;
            end;
          end
          else if LangChar(841, 6) = Key then
          begin
            if not (Validated in Entry.FileStatus) then
            begin
              Entry.FileStatus := Entry.FileStatus + [Validated];
              nl;
              UserNum := searchuser(Entry.Uploader, False);
              if UserNum >= 0 then
                if pynq(LangStr(889), True) then
                begin
                  OpenFile(UserFile, 64, SizeOf(UserRec));
                  Seek(UserFile, UserNum);
                  Read(UserFile, User);
                  Close(UserFile);
                  credituploader(Entry, True, False);
                end;
              lprintn(890);
            end
            else lprintn(891);
          end
          else if LangChar(841, 7) = Key then
          begin
            lprintn(892);
            lprintn(893);
            lprintn(894);
            if pynq(LangStr(895), False) then
            begin
              UserNum := searchuser(Entry.Uploader, False);
              if UserNum >= 0 then credituploader(Entry, False, False)
              else lprintn(896);
            end;
          end;
        end;
        if (LangChar($349, 2) <> Key) and (LangChar($349, 4) <> Key) then
        begin
          savefdesc(Entry, Description);
          OpenFile(FileBase, 65, SizeOf(FBRec));
          Seek(FileBase, Index);
          Write(FileBase, Entry);
          Close(FileBase);
        end;
      end;
      if LangChar(841, 9) = Key then
      begin
        Dec(Index);
        if Index = -1 then
        begin
          lprintn(899);
          Key := #13;
          Index := 0;
        end;
      end
      else Inc(Index);
      if Index >= Count then Stop := True;
    end;
  countfiles;
end;

{ Update ReportOnly and FailedOnly during testfiles. }
procedure testfiles;
var
  UserNum, Area: Integer;  { User number and area for testfiles }
  Key: Char;  { Key for testfiles }
  ShowArea, AbortScan, AllAreas, ReportOnly, FailedOnly: Boolean;  { Show area, abort scan, all areas, report only and failed only flag for testfiles }
  Entry: FBRec;  { Working FBRec record }
  Description: FileDescription;  { Description for testfiles }

  { Test area and update SavedArea. }
  procedure TestArea(Area: Integer);
  var
    Index, Count, SavedArea: Integer;  { Index, count and saved area for TestArea }
    Choice: Char;  { Selected option }
    Points: String[5];  { Points for TestArea }
    User: UserRec;  { Data read from UserFile }
  begin
    SavedArea := CurrentFileAreaNum;
    changefileboard(Area);
    if CurrentFileAreaNum = Area then
    begin
      fiscan(CurrentFileAreaNum);
      if ShowArea then nl;
      statline(LangStr(504));
      abort := False;
      ShowArea := False;
      OpenFile(FileBase, 64, SizeOf(FBRec));
      Count := FileSize(FileBase);
      Close(FileBase);
      Index := 0;
      while ((Index < Count) and not HangUp) and not abort do
      begin
        OpenFile(FileBase, 64, SizeOf(FBRec));
        Seek(FileBase, Index);
        Read(FileBase, Entry);
        Close(FileBase);
        if not (Validated in Entry.FileStatus) then
        begin
          if not ShowArea then nl;
          ShowArea := True;
          loadfdesc(Entry, Description);
          nl;
          showfile(Entry, Description, False);
          nl;
          if FailedOnly then
          begin
            if ReportOnly then
            begin
              Points := '';
              input(LangStr(904), Points, 5, 1, 0);
              if Points = LangChar(905, 1) then abort := True;
              if (Points <> '') and (Points <> LangChar($389, 1)) then
              begin
                Entry.FilePoints := value(Points);
                Entry.FileStatus := Entry.FileStatus + [Validated];
                OpenFile(FileBase, 65, SizeOf(FBRec));
                Seek(FileBase, Index);
                Write(FileBase, Entry);
                Close(FileBase);
                UserNum := searchuser(Entry.Uploader, False);
                if UserNum >= 0 then
                begin
                  OpenFile(UserFile, 64, SizeOf(UserRec));
                  Seek(UserFile, UserNum);
                  Read(UserFile, User);
                  Close(UserFile);
                  credituploader(Entry, True, True);
                end;
              end;
            end
            else
              repeat
                lpromptn(907);
                onek(Choice, LangStr(908));
                if LangChar(908, 4) = Choice then abort := True
                else if LangChar(908, 3) = Choice then
                begin
                  abort := False;
                  viewarc(sqoutsp(CurrentFileArea.Path + Entry.FileName));
                  abort := False;
                end
                else if LangChar(908, 1) = Choice then
                begin
                  Entry.FileStatus := Entry.FileStatus + [Validated];
                  OpenFile(FileBase, 65, SizeOf(FBRec));
                  Seek(FileBase, Index);
                  Write(FileBase, Entry);
                  Close(FileBase);
                  UserNum := searchuser(Entry.Uploader, False);
                  if UserNum >= 0 then
                  begin
                    OpenFile(UserFile, 64, SizeOf(UserRec));
                    Seek(UserFile, UserNum);
                    Read(UserFile, User);
                    Close(UserFile);
                    credituploader(Entry, True, False);
                  end;
                end;
              until HangUp or (LangChar($38C, 3) <> Choice);
          end
          else
          begin
            Entry.FileStatus := Entry.FileStatus + [Validated];
            OpenFile(FileBase, 65, SizeOf(FBRec));
            Seek(FileBase, Index);
            Write(FileBase, Entry);
            Close(FileBase);
            UserNum := searchuser(Entry.Uploader, False);
            if UserNum >= 0 then
            begin
              OpenFile(UserFile, 64, SizeOf(UserRec));
              Seek(UserFile, UserNum);
              Read(UserFile, User);
              Close(UserFile);
              credituploader(Entry, True, False);
            end;
          end;
        end;
        Inc(Index);
      end;
    end;
    loadfileboard(SavedArea);
  end;

begin
  lprintn(900);
  lpromptn(901);
  onek(Key, LangStr(902));
  if LangChar(902, 4) <> Key then
  begin
    ReportOnly := LangChar(902, 3) = Key;
    FailedOnly := LangChar(902, 2) <> Key;
    AllAreas := pynq(LangStr(903), False);
    abort := False;
    ShowArea := True;
    statline('');
    if AllAreas then
    begin
      Area := 0;
      while not abort and (Area < maxulb) and not HangUp do
      begin
        if fbaseac(Area) then TestArea(Area);
        Inc(Area);
        if not FailedOnly then lil := 0;
        wkey;
      end;
    end
    else TestArea(CurrentFileAreaNum);
  end;
  nl;
end;

end.
