with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Containers.Ordered_Maps;
with Ada.Containers.Vectors;
with Ada.Finalization;
with Ada.Strings.Hash;

with Shaping;
with Shaping.Fonts;

private package Guikit.Complex_Text is
   --  Words of the joined scripts (Guikit.Joined_Scripts), of Arabic and its
   --  relatives, and syllables of Korean letters, as the glyphs of a font:
   --  which it takes, in which order and where, worked out by the shaping
   --  crate from the font's own tables. It draws nothing; Guikit.Text does.

   --  One glyph of a word.
   --
   --  @field Glyph Its index in the font.
   --  @field X How far right of the word's start its origin is, in ems.
   --  @field Y How far above the baseline its origin is, in ems.
   type Placed_Glyph is record
      Glyph : Natural := 0;
      X, Y  : Float := 0.0;
   end record;

   --  A word's glyphs, left to right.
   package Glyph_Vectors is new Ada.Containers.Vectors (Positive, Placed_Glyph);

   --  A shaped word.
   --
   --  @field Valid Whether the font could shape it.
   --  @field Width Its width in ems.
   --  @field Glyphs Its glyphs, left to right as the font has them drawn.
   type Word is record
      Valid  : Boolean := False;
      Width  : Float := 0.0;
      Glyphs : Glyph_Vectors.Vector;
   end record;

   --  The fonts words were shaped with, and the words, kept for the next
   --  frame. Used by one task at a time.
   type Shaper is limited private;

   --  Forget every font and word.
   --
   --  @param Item What to empty, as its renderer loads other fonts.
   procedure Reset (Item : in out Shaper);

   --  A word shaped with a font.
   --
   --  @param Item Where fonts and words are kept.
   --  @param Font_Index The font's place in its renderer's chain.
   --  @param Font_Path The font's file, as Textrender names it.
   --  @param Text UTF-8 text of one script, in stored order, joiners included.
   --  @return The word; not Valid when the font cannot be read, lacks one of
   --  the letters or shaping fails, as for more codepoints than the shaping
   --  crate takes at once.
   function Shaped
     (Item       : in out Shaper;
      Font_Index : Natural;
      Font_Path  : String;
      Text       : String) return Word;

private

   --  A font file's bytes, which the shaping crate's font borrows.
   type Bytes_Access is access Shaping.Byte_Array;

   --  A font as the shaping crate reads it.
   --
   --  @field Bytes The file, kept while Font is.
   --  @field Font The face shaped with.
   --  @field Units Its units per em; 0 when it could not be read.
   type Loaded_Font is record
      Bytes : Bytes_Access;
      Font  : Shaping.Fonts.Font;
      Units : Natural := 0;
   end record;

   --  The fonts read, by their place in the renderer's chain.
   package Font_Maps is new Ada.Containers.Ordered_Maps (Natural, Loaded_Font);

   --  Words by the font's index and their text.
   package Word_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (String, Word, Ada.Strings.Hash, "=");

   --  Fonts by their place in the chain, and the words shaped with them.
   --
   --  @field Fonts The fonts read so far.
   --  @field Words The words shaped so far.
   type Shaper is new Ada.Finalization.Limited_Controlled with record
      Fonts : Font_Maps.Map;
      Words : Word_Maps.Map;
   end record;

   --  Free the font files as the renderer that kept them goes.
   --
   --  @param Item What is released.
   overriding procedure Finalize (Item : in out Shaper);

end Guikit.Complex_Text;
