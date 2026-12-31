with Ada.Containers;
with Ada.Streams.Stream_IO;
with Ada.Unchecked_Deallocation;

with Shaping.Arabic;
with Shaping.Faces;
with Shaping.Hangul;
with Shaping.Indic;
with Shaping.Positioning;
with Shaping.Results;
with Shaping.Scripts;
with Shaping.USE_Engine;

with Textrender.Fonts;

with Guikit.Joined_Scripts;
with Guikit.Utf8;

package body Guikit.Complex_Text is

   use type Ada.Containers.Count_Type;
   use type Joined_Scripts.Script;
   use type Shaping.Code_Point;
   use type Shaping.Glyph_ID;

   procedure Free is new Ada.Unchecked_Deallocation (Shaping.Byte_Array, Bytes_Access);

   --  Words kept at most; a folder shows far fewer.
   Max_Words : constant := 4_096;

   --  A font file longer than this is none of these scripts'.
   Max_Font_Bytes : constant := 64 * 1024 * 1024;

   --  A Korean syllable is one em wide.
   Max_Syllable_Width : constant := 1.2;

   procedure Reset (Item : in out Shaper) is
   begin
      Item.Words.Clear;
      for Font of Item.Fonts loop
         Free (Font.Bytes);
      end loop;
      Item.Fonts.Clear;
   end Reset;

   overriding procedure Finalize (Item : in out Shaper) is
   begin
      Reset (Item);
   end Finalize;

   --  The bytes of a file, or null when it cannot be read whole.
   function Contents_Of (Path : String) return Bytes_Access is
      use Ada.Streams.Stream_IO;
      File   : File_Type;
      Result : Bytes_Access;
   begin
      Open (File, In_File, Path);
      if Size (File) in 1 .. Max_Font_Bytes then
         Result := new Shaping.Byte_Array (1 .. Positive (Size (File)));
         Shaping.Byte_Array'Read (Stream (File), Result.all);
      end if;
      Close (File);
      return Result;
   exception
      when others =>
         --  A font that cannot be read shapes nothing: its words are then drawn
         --  letter by letter, as without this package.
         if Is_Open (File) then
            Close (File);
         end if;
         Free (Result);
         return null;
   end Contents_Of;

   function Load (Path : String) return Loaded_Font is
      Result : Loaded_Font;
      Face   : Shaping.Faces.Face;
      Units  : Natural := 0;
   begin
      Result.Bytes := Contents_Of (Textrender.Fonts.Face_File (Path));
      if Result.Bytes /= null
        and then Shaping.Results.Is_Success
          (Shaping.Faces.From_Borrowed_Bytes (Result.Bytes.all'Unchecked_Access, Face))
      then
         Result.Font :=
           Shaping.Fonts.Create (Face, Shaping.Face_Index (Textrender.Fonts.Face_Index (Path)));
         if Shaping.Fonts.Is_Valid (Result.Font)
           and then Shaping.Results.Is_Success (Shaping.Fonts.Units_Per_Em (Result.Font, Units))
         then
            Result.Units := Units;
         end if;
      end if;
      return Result;
   end Load;

   --  Text shaped and placed with a font that was read.
   function Shape_Word (Font : Loaded_Font; Text : String) return Word is
      Points : Shaping.Code_Point_Array (1 .. Text'Length);
      Count  : Natural := 0;
      Index  : Integer := Text'First;
      Point  : Natural;
      Script : Shaping.Scripts.Script_ID := Shaping.Scripts.Unknown_Script;
      First  : Shaping.Code_Point := 0;
      Glyphs : Shaping.Indic.Shaped_Glyph_Array (1 .. Shaping.Positioning.Max_Glyphs);
      Total  : Natural := 0;
      Result : Word;

      --  Place the glyphs, whose script records are Tags. A right-to-left
      --  word's last glyph is its leftmost.
      procedure Place
        (Tags          : String;
         Marks         : Shaping.Positioning.Mark_Widths;
         Right_To_Left : Boolean := False)
      is
         Placed     : Shaping.Positioning.Positioned_Glyph_Array (1 .. Total);
         Positioned : Boolean;
         Pen        : Integer := 0;
         Em         : constant Float := Float (Font.Units);
      begin
         if (for some K in Placed'Range => Glyphs (K).ID = 0) then
            return;
         end if;
         for K in Placed'Range loop
            Placed (K) := (ID => Glyphs (K).ID, Part => Glyphs (K).Part, others => 0);
         end loop;
         if Shaping.Results.Is_Success
           (Shaping.Positioning.Position (Font.Font, Tags, Right_To_Left, Marks, Placed, Positioned))
         then
            for K in Placed'Range loop
               declare
                  Item : Shaping.Positioning.Positioned_Glyph renames
                    Placed (if Right_To_Left then Placed'Last + 1 - K else K);
               begin
                  Result.Glyphs.Append
                    (Placed_Glyph'(Glyph => Natural (Item.ID),
                                   X     => Float (Pen + Item.X_Offset) / Em,
                                   Y     => Float (Item.Y_Offset) / Em));
                  Pen := Pen + Item.X_Advance;
               end;
            end loop;
            Result.Width := Float (Pen) / Em;
            Result.Valid := True;
         end if;
      end Place;
   begin
      while Index <= Text'Last loop
         Guikit.Utf8.Decode_Next_Codepoint (Text, Index, Point);
         Count := Count + 1;
         Points (Count) := Shaping.Code_Point (Point);
         if First = 0 and then Joined_Scripts.Script_Of (Point) /= Joined_Scripts.Not_Joined then
            First := Shaping.Code_Point (Point);
         end if;
      end loop;
      if Count = 0 or else Count > Shaping.Indic.Max_Text then
         return Result;
      elsif Shaping.Arabic.Is_Arabic (Points (1)) then
         declare
            Letters : Shaping.Arabic.Shaped_Glyph_Array (1 .. Glyphs'Length);
         begin
            if Shaping.Results.Is_Success (Shaping.Arabic.Shape (Font.Font, Points (1 .. Count), Letters, Total)) then
               for K in 1 .. Total loop
                  Glyphs (K) := (ID => Letters (K).ID, Part => Letters (K).Part, others => <>);
               end loop;
               Place (Shaping.Arabic.Script_Tag (Points (1 .. Count)), Shaping.Positioning.Zeroed_Last,
                      Right_To_Left => True);
            end if;
         end;
         return Result;
      elsif Shaping.Hangul.Is_Hangul (Points (1)) then
         if Shaping.Results.Is_Success (Shaping.Hangul.Shape (Font.Font, Points (1 .. Count), Glyphs, Total)) then
            Place ("hang", Shaping.Positioning.Kept);
         end if;
         --  A font without the letters' joining forms sets them side by side.
         if Result.Width > Max_Syllable_Width then
            return (others => <>);
         end if;
         return Result;
      elsif First = 0 then
         return Result;
      end if;

      Script := Shaping.Indic.Script_Of (First);
      if Shaping.Indic.Supports (Script) then
         if Shaping.Results.Is_Success
           (Shaping.Indic.Shape (Font.Font, Points (1 .. Count), Script, Glyphs, Total))
         then
            Place (Shaping.Indic.Script_Tags (Script), Shaping.Positioning.Kept);
         end if;
      else
         declare
            Tag : constant String := Shaping.USE_Engine.Script_Tag (First);
         begin
            if Tag'Length = 4
              and then Shaping.Results.Is_Success
                (Shaping.USE_Engine.Shape (Font.Font, Points (1 .. Count), Tag, Glyphs, Total))
            then
               Place ((if Tag = "mym2" then "mym2mymr" else Tag),
                      Shaping.USE_Engine.Marks (Font.Font, Tag),
                      Right_To_Left => Joined_Scripts.Is_Right_To_Left (Joined_Scripts.Script_Of (Natural (First))));
            end if;
         end;
      end if;
      return Result;
   end Shape_Word;

   function Shaped
     (Item       : in out Shaper;
      Font_Index : Natural;
      Font_Path  : String;
      Text       : String) return Word
   is
      Key : constant String := Font_Index'Image & ' ' & Text;
   begin
      if Item.Words.Contains (Key) then
         return Item.Words (Key);
      end if;
      if not Item.Fonts.Contains (Font_Index) then
         Item.Fonts.Insert (Font_Index, Load (Font_Path));
      end if;
      declare
         Font   : constant Loaded_Font := Item.Fonts (Font_Index);
         Result : constant Word := (if Font.Units > 0 then Shape_Word (Font, Text) else (others => <>));
      begin
         if Item.Words.Length >= Max_Words then
            Item.Words.Clear;
         end if;
         Item.Words.Insert (Key, Result);
         return Result;
      end;
   end Shaped;

end Guikit.Complex_Text;
