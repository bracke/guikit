with Ada.Strings.Unbounded;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Ada.Wide_Wide_Characters.Handling;

with Guikit.Utf8;

package body Guikit.Unicode_Folding is

   function To_Lower_Ascii (Text : String) return String is
      Result : String := Text;
   begin
      for Char of Result loop
         if Char in 'A' .. 'Z' then
            Char := Character'Val (Character'Pos (Char) + 32);
         end if;
      end loop;
      return Result;
   end To_Lower_Ascii;

   function Fold_Case (Text : String) return String is
      --  Never a codepoint: marks a byte that starts no UTF-8 character.
      Invalid : constant := 16#11_0000#;
      Result  : Ada.Strings.Unbounded.Unbounded_String;
      Index   : Integer := Text'First;
      Run     : Integer := Text'First;

      --  A well-formed run, folded through Unicode.
      function Fold_Run (Run_Text : String) return String is
      begin
         if (for all C of Run_Text => Character'Pos (C) < 128) then
            return To_Lower_Ascii (Run_Text);
         end if;
         return Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode
           (Ada.Wide_Wide_Characters.Handling.To_Lower
              (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Decode (Compose (Run_Text))));
      exception
         --  Text Guikit decodes but Ada's codec refuses (a surrogate, an
         --  overlong form) or a Compose that fails on it: the run is still
         --  matched, case-folded as ASCII.
         when Ada.Strings.UTF_Encoding.Encoding_Error | Constraint_Error =>
            return To_Lower_Ascii (Run_Text);
      end Fold_Run;
   begin
      if (for all C of Text => Character'Pos (C) < 128) then
         return To_Lower_Ascii (Text);
      end if;
      while Index <= Text'Last loop
         declare
            Start : constant Integer := Index;
            Code  : Natural;
         begin
            Guikit.Utf8.Decode_Next_Codepoint (Text, Index, Code, Replacement_Codepoint => Invalid);
            if Code = Invalid then
               --  The run before it is folded; the stray byte stays as is.
               Ada.Strings.Unbounded.Append (Result, Fold_Run (Text (Run .. Start - 1)));
               Ada.Strings.Unbounded.Append (Result, Text (Start .. Index - 1));
               Run := Index;
            end if;
         end;
      end loop;
      Ada.Strings.Unbounded.Append (Result, Fold_Run (Text (Run .. Text'Last)));
      return Ada.Strings.Unbounded.To_String (Result);
   end Fold_Case;

end Guikit.Unicode_Folding;
