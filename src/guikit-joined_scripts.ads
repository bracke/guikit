--  The scripts whose letters join, change shape and change places within a
--  syllable: Devanagari, Bengali, Gurmukhi, Gujarati, Oriya, Tamil, Telugu,
--  Kannada, Malayalam, Sinhala, Tibetan, Myanmar, Khmer, Mongolian (written
--  along the line, as text here is not vertical), Tai Tham, Balinese,
--  Sundanese, Javanese and Meetei Mayek; Adlam, Hanifi Rohingya, Phags-pa,
--  Cham, Lepcha, Buginese, Limbu, Chakma and every rarer script whose Noto
--  font joins, stacks or moves letters. A word of one of
--  them is drawn as a whole (Guikit.Text), at its font's own spacing, in as
--  many cells as its letters are wide together. How wide each is, is known
--  here without a font, so that text measures the same wherever it is laid out.
package Guikit.Joined_Scripts is

   --  Which script a codepoint is of: its place in the code space, one number
   --  for each script. Not_Joined for any other.
   type Script is range 0 .. 16#1_FFFF#;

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
         when 16#1700# .. 16#1714# => 16#1700#,
         when 16#1720# .. 16#1734# => 16#1720#,
         when 16#1900# .. 16#194F# => 16#1900#,
         when 16#1A00# .. 16#1A1F# => 16#1A00#,
         when 16#1C00# .. 16#1C4F# => 16#1C00#,
         when 16#A800# .. 16#A82C# => 16#A800#,
         when 16#A840# .. 16#A873# => 16#A840#,
         when 16#A880# .. 16#A8D9# => 16#A880#,
         when 16#A930# .. 16#A953# => 16#A930#,
         when 16#AA00# .. 16#AA5F# => 16#AA00#,
         when 16#AAE0# .. 16#AAF6# => 16#ABC0#,
         when 16#10A00# .. 16#10A48# => 16#10A00#,
         when 16#10AC0# .. 16#10AEF# => 16#10AC0#,
         when 16#10B80# .. 16#10BAF# => 16#10B80#,
         when 16#10D00# .. 16#10D2F# => 16#10D00#,
         when 16#10F30# .. 16#10F54# => 16#10F30#,
         when 16#11000# .. 16#1107F# => 16#11000#,
         when 16#11080# .. 16#110BA# => 16#11080#,
         when 16#11100# .. 16#11146# => 16#11100#,
         when 16#11180# .. 16#111DC# => 16#11180#,
         when 16#11200# .. 16#1123E# => 16#11200#,
         when 16#112B0# .. 16#112F9# => 16#112B0#,
         when 16#11300# .. 16#11374# => 16#11300#,
         when 16#11400# .. 16#11461# => 16#11400#,
         when 16#11480# .. 16#114D9# => 16#11480#,
         when 16#11580# .. 16#115DD# => 16#11580#,
         when 16#11600# .. 16#11659# => 16#11600#,
         when 16#11680# .. 16#116C9# => 16#11680#,
         when 16#11700# .. 16#1173B# => 16#11700#,
         when 16#11800# .. 16#1183A# => 16#11800#,
         when 16#11A00# .. 16#11A47# => 16#11A00#,
         when 16#11A50# .. 16#11A9D# => 16#11A50#,
         when 16#11C00# .. 16#11C6C# => 16#11C00#,
         when 16#11C72# .. 16#11CB6# => 16#11C72#,
         when 16#11D00# .. 16#11D59# => 16#11D00#,
         when 16#11D60# .. 16#11DA9# => 16#11D60#,
         when 16#16F00# .. 16#16F9F# => 16#16F00#,
         when 16#1E900# .. 16#1E959# => 16#1E900#,
         when others               => Not_Joined);

   --  Whether a script is written from right to left.
   --
   --  @param Item A script.
   --  @return True for Adlam and the others that are.
   function Is_Right_To_Left (Item : Script) return Boolean is
     (Item in 16#10A00# | 16#10AC0# | 16#10B80# | 16#10D00# | 16#10F30# | 16#1E900#);

   --  Whether a codepoint is a sign that belongs to the letter before it: a
   --  vowel sign, a virama or another mark, whether or not it takes room.
   --
   --  @param Codepoint A Unicode codepoint.
   --  @return True for a mark of one of these scripts.
   function Is_Sign (Codepoint : Natural) return Boolean;

   --  Whether a codepoint joins the letter after it to the one before: a
   --  virama, where the script writes the two as one shape, Khmer's coeng, or
   --  a letter of Soyombo that is only written on the next.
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
