with Ada.Characters.Handling;
with Ada.Strings.Unbounded;

package body Guikit.Input.Shortcut_Names is

   function Key_Token (Key : Key_Code) return String is
      --  "KEY_PAGE_UP": the name after its prefix, without the underscores.
      Image  : constant String := Key_Code'Image (Key);
      Result : String (1 .. Image'Length);
      Last   : Natural := 0;
   begin
      if Key = Key_Unknown then
         return "";
      end if;
      for Index in Image'First + 4 .. Image'Last loop
         if Image (Index) /= '_' then
            Last := Last + 1;
            Result (Last) := Ada.Characters.Handling.To_Lower (Image (Index));
         end if;
      end loop;
      return Result (1 .. Last);
   end Key_Token;

   function Display_Text
     (Key       : Key_Code;
      Modifiers : Modifier_Set;
      Name_Of   : not null access function (Catalogue_Key : String) return String)
      return String
   is
      use Ada.Strings.Unbounded;
      Token  : constant String := Key_Token (Key);
      Result : Unbounded_String;

      function Key_Name return String is
      begin
         if Token'Length = 1 then
            return [1 => Ada.Characters.Handling.To_Upper (Token (Token'First))];
         elsif Token (Token'First) = 'f'
           and then Token'Length in 2 .. 3
           and then (for all C of Token (Token'First + 1 .. Token'Last) => C in '0' .. '9')
         then
            return "F" & Token (Token'First + 1 .. Token'Last);
         elsif Key = Key_Comma then
            return ",";
         elsif Key = Key_Equal then
            return "=";
         elsif Key = Key_Minus then
            return "-";
         else
            return Name_Of ("key.name." & Token);
         end if;
      end Key_Name;

      procedure Add_Modifier (Held : Modifier_Key; Name : String) is
      begin
         if Modifiers (Held) then
            Append (Result, Name_Of ("key.modifier." & Name));
            Append (Result, "+");
         end if;
      end Add_Modifier;
   begin
      if Token = "" then
         return "";
      end if;
      Add_Modifier (Control_Key, "control");
      Add_Modifier (Shift_Key, "shift");
      Add_Modifier (Alt_Key, "alt");
      Add_Modifier (Meta_Key, "meta");
      Append (Result, Key_Name);
      return To_String (Result);
   end Display_Text;

end Guikit.Input.Shortcut_Names;
