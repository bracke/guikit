--  The scripts whose letters join, change shape and change places within a
--  syllable: Devanagari, Bengali, Gurmukhi, Gujarati, Oriya, Tamil, Telugu,
--  Kannada, Malayalam, Sinhala, Tibetan, Myanmar, Khmer, Mongolian (written
--  along the line, as text here is not vertical), Tai Tham, Balinese,
--  Sundanese, Javanese and Meetei Mayek. A word of one of
--  them is drawn as a whole (Guikit.Text), at its font's own spacing, in as
--  many cells as its letters are wide together. How wide each is, is known
--  here without a font, so that text measures the same wherever it is laid out.
package Guikit.Joined_Scripts is

   --  Which script a codepoint is of: its place in the code space, one number
   --  for each script. Not_Joined for any other.
   type Script is range 0 .. 16#FFFF#;

   --  The script of a codepoint whose letters stand each for itself.
   Not_Joined : constant Script := 0;

   --  The cell's parts widths are counted in.
   Cell_Parts : constant := 32;

   --  Which of these scripts a codepoint is of.
   --
   --  @param Codepoint A Unicode codepoint.
   --  @return Its script, or Not_Joined.
   function Script_Of (Codepoint : Natural) return Script is
     (case Codepoint is
         when 16#0900# .. 16#0DFF# => Script (Codepoint - Codepoint mod 16#80#),
         when 16#0F00# .. 16#0FFF# => 16#0F00#,
         when 16#1000# .. 16#109F# => 16#1000#,
         when 16#1780# .. 16#17FF# => 16#1780#,
         when 16#180B# .. 16#18AF# => 16#1800#,
         when 16#1A20# .. 16#1AAF# => 16#1A20#,
         when 16#1B00# .. 16#1B7F# => 16#1B00#,
         when 16#1B80# .. 16#1BBF# => 16#1B80#,
         when 16#A980# .. 16#A9DF# => 16#A980#,
         when 16#ABC0# .. 16#ABFF# => 16#ABC0#,
         when others               => Not_Joined);

   --  Whether a codepoint is a sign that belongs to the letter before it: a
   --  vowel sign, a virama or another mark, whether or not it takes room.
   --
   --  @param Codepoint A Unicode codepoint.
   --  @return True for a mark of one of these scripts.
   function Is_Sign (Codepoint : Natural) return Boolean;

   --  Whether a codepoint joins the letter after it to the one before: a
   --  virama, where the script writes the two as one shape, or Khmer's coeng.
   --
   --  @param Codepoint A Unicode codepoint.
   --  @return True when the next letter goes on with the same character.
   function Joins_Next (Codepoint : Natural) return Boolean;

   --  How wide a codepoint is in a word, in Cell_Parts of a cell: the advance
   --  its Noto font gives it, less where a virama before it has it written
   --  smaller, below or into its neighbour. By how much less is the script's
   --  own, chosen so that the words of a script come out as wide as shaped.
   --
   --  @param Codepoint A codepoint of one of these scripts.
   --  @param Previous The codepoint before it, or 0.
   --  @return Its width.
   function Width_Of (Codepoint, Previous : Natural) return Natural
   with Pre => Script_Of (Codepoint) /= Not_Joined;

end Guikit.Joined_Scripts;
