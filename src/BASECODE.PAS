{ Radix conversion and name decoding. }
unit BaseCode;

{$A+,B+,F+,G-,I-,R-,S-,V-}

interface

function RadixStr(Value: LongInt; Radix: Word; Width: Byte): String;
function DecodeName(Encoded: String): String;

{ Initialized alphabet at DS:$0CDC. It is public so the two-pass matcher
  resolves its moving address through re/dseg.toml (RadixDigits). }
const
  RadixDigits: array[0..45] of Char =
    '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ!@#$%^&*()';

implementation
uses JAM;


{ Convert the value to the requested base and pad on the left with zeroes. }
function RadixStr(Value: LongInt; Radix: Word; Width: Byte): String;
var
  Digits: String;  { Digits for RadixStr }
begin
  Digits := '';
  repeat
    Digits := RadixDigits[Value mod Radix] + Digits;
    Value := Value div Radix
  until Value = 0;
  while Length(Digits) < Width do
    Digits := '0' + Digits;
  RadixStr := Digits
end;

{ Recover the original name from its encoded characters. }
function DecodeName(Encoded: String): String;
var
  Decoded: String;  { Decoded for DecodeName }
  Key, LengthKey, Count: Byte;  { Key, length key and count for DecodeName }
  Index: Integer;  { Index into Encoded }
begin
  Decoded := '';
  Count := Length(Encoded);
  LengthKey := 19 * Pred(Pos(Encoded[1], RadixDigits)) +
               Pred(Pos(Encoded[2], RadixDigits));
  Key := 17 * Pred(Pos(Char(Byte(Encoded[Count - 2]) xor LengthKey), RadixDigits)) +
         Pred(Pos(Char(Byte(Encoded[Count - 1]) xor LengthKey), RadixDigits));
  Count := Byte(Encoded[Count]) xor Key;
  for Index := 3 to Count + 2 do
    Decoded := Decoded + Char(Byte(Encoded[Index]) xor Key);
  DecodeName := Decoded
end;

end.
