unit FILETEST;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

procedure editfiles;
procedure testfiles;

implementation

uses
  SYSOP2, Common, Common3, FileUtil, FileTag, ArcView, Logon2, DosFile,
  Dos, File1, TimeJunk;

procedure editfiles;
type
  PInteger = ^Integer;
var
  Answer, OriginalName, SavedName, Filter: String[20];
  OldPath, NewPath: String;
  DataFile: File;
  Entry: FBRec;
  Description: FileDescription;
  UserNum, Index, Count: Integer;
  Passed, Deleted, Changed, Done, Stop: Boolean;
  Key, Choice: Char;
  Number: LongInt;
  Stamp: DateTime;
  DecodedStamp: DateTimeRec;
  User: UserRec;

  procedure ToggleStatus(Flag: FBStat);
  begin
    if Flag in Entry.FileStatus then Exclude(Entry.FileStatus, Flag)
    else Include(Entry.FileStatus, Flag);
  end;

begin
  lil := 0;
  gfn(Filter, LangStr($343));
  abort := False;
  fiscan(CurrentFileAreaNum);
  OpenFile(FileBase, $40, SizeOf(FBRec));
  Count := FileSize(FileBase);
  Close(FileBase);
  Index := 0;
  Stop := False;
  if Count = 0 then lprintn($34B)
  else
    while not Stop and not HangUp do
    begin
      OpenFile(FileBase, $40, SizeOf(FBRec));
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
          lpromptn($34A);
          onek(Key, 'Q?123456789' + LangStr($349) + #13);
          if Key = #13 then Done := True
          else if LangChar($349, 8) = Key then
          begin
            Stop := True;
            Done := True;
          end
          else if Key = '?' then
          begin
            lprintn($344);
            lprintn($345);
            lprintn($346);
            lprintn($347);
            lprintn($348);
          end
          else if Key = '1' then
          begin
            nl;
            Answer := '';
            SavedName := Entry.FileName;
            inputset(LangStr($34E), Answer, 12,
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
                  if IOResult <> 0 then lprintn($34F)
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
              if pynq(LangStr($350), True) then
              begin
                Assign(DataFile, sqoutsp(CurrentFileArea.Path + Entry.FileName));
                OpenFile(DataFile, $40, 1);
                if IOResult = 0 then
                begin
                  GetFTime(DataFile, Number);
                  UnpackTime(Number, Stamp);
                  Move(Stamp, DecodedStamp, SizeOf(Stamp));
                  Entry.FileDate := COMMON.dt2unix(DecodedStamp);
                  Close(DataFile);
                end
                else lprintn($351);
              end
              else inputdatetime(LangStr($352), Entry.FileDate, True, False);
            end
            else
            begin
              lprintn($34D);
              Key := '?';
            end;
          end
          else if Key = '4' then
          begin
            if not (Offline in Entry.FileStatus) then
            begin
              if pynq(LangStr($353), True) then
              begin
                Assign(DataFile, sqoutsp(CurrentFileArea.Path + Entry.FileName));
                OpenFile(DataFile, $40, 1);
                if IOResult = 0 then
                begin
                  Number := FileSize(DataFile);
                  Entry.Size := Number;
                  Close(DataFile);
                end
                else lprintn($351);
              end
              else
              begin
                lpromptn($354);
                onek(Choice, #13 + LangStr($355));
                if LangChar($355, 1) = Choice then
                begin
                  if inlq(LangStr($356), Number, 0, $3FFF80) then Entry.Size := Number;
                end
                else if LangChar($355, 2) = Choice then
                  if inlq(LangStr($357), Number, 0, $FFF) then Entry.Size := Number * 1024;
              end;
            end
            else
            begin
              lprintn($34C);
              Key := '?';
            end;
          end
          else if Key = '5' then
          begin
            if pynq(LangStr($358), True) then Entry.FilePoints := filepoints(Entry.Size, Config.ULFPForFile)
            else inw(LangStr($359), PInteger(@Entry.FilePoints)^, 0, -1);
          end
          else if Key = '6' then
            repeat
              lprint(LangStr($35C) + Entry.Uploader);
              lprint(LangStr($35D) + unix2ufmt(Entry.ULDate));
              lpromptn($35E);
              onek(Choice, LangStr($35F) + #13);
              if Choice <> #13 then nl;
              if LangChar($35F, 1) = Choice then
              begin
                Answer := Entry.Uploader;
                input(LangStr($360), Answer, 36, 3, 0);
                if finduser(Answer) > -1 then Entry.Uploader := Answer
                else if pynq(LangStr($361), True) then Entry.Uploader := Answer;
              end
              else if LangChar($35F, 2) = Choice then
                inputdatetime(LangStr($362), Entry.ULDate, True, False);
            until HangUp or (LangChar($35F, 3) = Choice)
          else if Key = '7' then
            repeat
              lprint(LangStr($363) + cstrl(Entry.Downloads) + ' ' +
                aonoff(Entry.Downloads = 1, LangStr($5C), LangStr($5D)));
              lprint(LangStr($364) + unix2ufmt(Entry.DLDate));
              lpromptn($365);
              onek(Choice, LangStr($366) + #13);
              if Choice <> #13 then nl;
              if LangChar($366, 1) = Choice then
                inw(LangStr($367), PInteger(@Entry.Downloads)^, 0, -1)
              else if LangChar($366, 2) = Choice then
                inputdatetime(LangStr($368), Entry.DLDate, True, False);
            until HangUp or (LangChar($366, 3) = Choice)
          else if Key = '8' then
            repeat
              lprint(LangStr($369) + fstatus(Entry));
              lpromptn($36A);
              onek(Choice, LangStr($36E) + #13);
              if LangChar($36E, 7) = Choice then
              begin
                lprintn($36B);
                lprintn($36C);
                lprintn($36D);
              end
              else if LangChar($36E, 1) = Choice then ToggleStatus(Available)
              else if LangChar($36E, 2) = Choice then ToggleStatus(FreeDL)
              else if LangChar($36E, 3) = Choice then ToggleStatus(Hatch)
              else if LangChar($36E, 4) = Choice then ToggleStatus(Offline)
              else if LangChar($36E, 5) = Choice then ToggleStatus(NoTime)
              else if LangChar($36E, 6) = Choice then
                if pynq(LangStr($36F), False) then ToggleStatus(Validated)
                else lprintn($370);
            until HangUp or (LangChar($36E, 8) = Choice)
          else if Key = '9' then
          begin
            nl;
            filepassword(Entry, Changed);
          end
          else if LangChar($349, 9) = Key then
          begin
            if Index = 0 then lprintn($383)
            else Done := True;
          end
          else if LangChar($349, 1) = Key then
          begin
            abort := False;
            viewarc(sqoutsp(CurrentFileArea.Path + Entry.FileName));
            abort := False;
          end
          else if LangChar($349, 2) = Key then
          begin
            setparam(1, sqoutsp(Entry.FileName));
            if not (fbcdrom in CurrentFileArea.FStatus) then
            begin
              if exist(CurrentFileArea.Path + sqoutsp(Entry.FileName)) then
              begin
                if pynq(LangStr($381), True) then
                  kill(CurrentFileArea.Path + sqoutsp(Entry.FileName));
              end
              else lprintn($342);
            end;
            if pynq(LangStr($382), True) then
            begin
              deleteff(Index);
              Dec(Index);
              Dec(Count);
              Done := True;
            end
            else Key := '!';
            if pynq(LangStr($37F), False) then
            begin
              UserNum := searchuser(Entry.Uploader, False);
              if UserNum >= 0 then credituploader(Entry, False, False)
              else lprintn($380);
            end;
          end
          else if LangChar($349, 3) = Key then
          begin
            nl;
            lpromptn($2B3);
            getdiz(CurrentFileArea.Path, Entry, Description, False, Changed);
          end
          else if LangChar($349, 4) = Key then
          begin
            repeat
              Answer := '';
              inputmain(LangStr($376), Answer,
                ['0'..'9', LangChar($377, 1), LangChar($377, 2)], 0, 5, 1, 0);
              if Answer = '' then Answer := LangChar($377, 2);
              if Answer = LangChar($377, 1) then fbaselist(False);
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
              else lprintn($378);
            end;
          end
          else if LangChar($349, 5) = Key then
          begin
            if Config.VirusScanner <> '' then
            begin
              lpromptn($2A9);
              virusscan(Passed, sqoutsp(CurrentFileArea.Path + Entry.FileName));
              SavedName := Entry.FileName;
              checktestinfo(Entry, Description, Passed);
              if Passed then
              begin
                lprintn($2AA);
                Entry.FileStatus := Entry.FileStatus + [Available];
              end
              else
              begin
                lprintn($2AB);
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
          else if LangChar($349, 6) = Key then
          begin
            if not (Validated in Entry.FileStatus) then
            begin
              Entry.FileStatus := Entry.FileStatus + [Validated];
              nl;
              UserNum := searchuser(Entry.Uploader, False);
              if UserNum >= 0 then
                if pynq(LangStr($379), True) then
                begin
                  OpenFile(UserFile, $40, SizeOf(UserRec));
                  Seek(UserFile, UserNum);
                  Read(UserFile, User);
                  Close(UserFile);
                  credituploader(Entry, True, False);
                end;
              lprintn($37A);
            end
            else lprintn($37B);
          end
          else if LangChar($349, 7) = Key then
          begin
            lprintn($37C);
            lprintn($37D);
            lprintn($37E);
            if pynq(LangStr($37F), False) then
            begin
              UserNum := searchuser(Entry.Uploader, False);
              if UserNum >= 0 then credituploader(Entry, False, False)
              else lprintn($380);
            end;
          end;
        end;
        if (LangChar($349, 2) <> Key) and (LangChar($349, 4) <> Key) then
        begin
          savefdesc(Entry, Description);
          OpenFile(FileBase, $41, SizeOf(FBRec));
          Seek(FileBase, Index);
          Write(FileBase, Entry);
          Close(FileBase);
        end;
      end;
      if LangChar($349, 9) = Key then
      begin
        Dec(Index);
        if Index = -1 then
        begin
          lprintn($383);
          Key := #13;
          Index := 0;
        end;
      end
      else Inc(Index);
      if Index >= Count then Stop := True;
    end;
  countfiles;
end;

procedure testfiles;
var
  UserNum, Area: Integer;
  Key: Char;
  ShowArea, AbortScan, AllAreas, ReportOnly, FailedOnly: Boolean;
  Entry: FBRec;
  Description: FileDescription;

  procedure TestArea(Area: Integer);
  var
    Index, Count, SavedArea: Integer;
    Choice: Char;
    Points: String[5];
    User: UserRec;
  begin
    SavedArea := CurrentFileAreaNum;
    changefileboard(Area);
    if CurrentFileAreaNum = Area then
    begin
      fiscan(CurrentFileAreaNum);
      if ShowArea then nl;
      statline(LangStr($1F8));
      abort := False;
      ShowArea := False;
      OpenFile(FileBase, $40, SizeOf(FBRec));
      Count := FileSize(FileBase);
      Close(FileBase);
      Index := 0;
      while ((Index < Count) and not HangUp) and not abort do
      begin
        OpenFile(FileBase, $40, SizeOf(FBRec));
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
              input(LangStr($388), Points, 5, 1, 0);
              if Points = LangChar($389, 1) then abort := True;
              if (Points <> '') and (Points <> LangChar($389, 1)) then
              begin
                Entry.FilePoints := value(Points);
                Entry.FileStatus := Entry.FileStatus + [Validated];
                OpenFile(FileBase, $41, SizeOf(FBRec));
                Seek(FileBase, Index);
                Write(FileBase, Entry);
                Close(FileBase);
                UserNum := searchuser(Entry.Uploader, False);
                if UserNum >= 0 then
                begin
                  OpenFile(UserFile, $40, SizeOf(UserRec));
                  Seek(UserFile, UserNum);
                  Read(UserFile, User);
                  Close(UserFile);
                  credituploader(Entry, True, True);
                end;
              end;
            end
            else
              repeat
                lpromptn($38B);
                onek(Choice, LangStr($38C));
                if LangChar($38C, 4) = Choice then abort := True
                else if LangChar($38C, 3) = Choice then
                begin
                  abort := False;
                  viewarc(sqoutsp(CurrentFileArea.Path + Entry.FileName));
                  abort := False;
                end
                else if LangChar($38C, 1) = Choice then
                begin
                  Entry.FileStatus := Entry.FileStatus + [Validated];
                  OpenFile(FileBase, $41, SizeOf(FBRec));
                  Seek(FileBase, Index);
                  Write(FileBase, Entry);
                  Close(FileBase);
                  UserNum := searchuser(Entry.Uploader, False);
                  if UserNum >= 0 then
                  begin
                    OpenFile(UserFile, $40, SizeOf(UserRec));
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
            OpenFile(FileBase, $41, SizeOf(FBRec));
            Seek(FileBase, Index);
            Write(FileBase, Entry);
            Close(FileBase);
            UserNum := searchuser(Entry.Uploader, False);
            if UserNum >= 0 then
            begin
              OpenFile(UserFile, $40, SizeOf(UserRec));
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
  lprintn($384);
  lpromptn($385);
  onek(Key, LangStr($386));
  if LangChar($386, 4) <> Key then
  begin
    ReportOnly := LangChar($386, 3) = Key;
    FailedOnly := LangChar($386, 2) <> Key;
    AllAreas := pynq(LangStr($387), False);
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
