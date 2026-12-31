private package Guikit.Rare_Scripts is

   --  Fonts for the scripts few names are written in: those of small communities,
   --  as Dhivehi's Thaana, Manipuri's Meetei Mayek and Santali's Ol Chiki, and
   --  those no longer written, as hieroglyphs. There are about a hundred, a Noto
   --  font each, so none is among Guikit.Fonts' fallbacks, which are opened at
   --  every start: Guikit.Text opens one when the first of its letters is drawn.

   --  How many blocks of letters there are.
   Block_Count : constant := 115;

   --  A block of code points one font has the letters of; No_Block for a code
   --  point of none.
   type Block_Number is range 0 .. Block_Count;

   --  The number of no block.
   No_Block : constant Block_Number := 0;

   --  One flag for each block.
   type Block_Flags is array (Block_Number range 1 .. Block_Count) of Boolean with Pack;

   --  The block a code point is in.
   --
   --  @param Codepoint A Unicode codepoint.
   --  @return Its block, or No_Block when it is of none of these scripts.
   function Block_Of (Codepoint : Natural) return Block_Number;

   --  The font file for a block, where this host has it installed.
   --
   --  @param Block The block.
   --  @return The file's path, or "" when it is not installed.
   function Font_Path (Block : Block_Number) return String;

end Guikit.Rare_Scripts;
