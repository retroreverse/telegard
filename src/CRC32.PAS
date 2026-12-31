{ Incremental CRC-32 calculation. }
unit CRC32;

{$F+,O+}

interface

function UpdateCRC32(InitCRC: LongInt; var InBuf; InLen: Word): LongInt;

implementation
uses SPAWNO;


{$L CRC32.OBJ}

function UpdateCRC32; external;

end.
