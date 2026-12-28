with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

with Guikit.Draw;
with Guikit.Layout;

--  A read-only preview of a text file in a box: its lines wrapped to the
--  box's width, scrolled by whole rows, and coloured as the source the
--  file's name says it is (Guikit.Code_Highlight). The caller keeps the
--  lines and the scroll offset; this wraps, measures and draws.
package Guikit.Text_Preview is

   --  One drawn row: its text, the line it is part of, and where in that
   --  line (a byte index) it starts.
   type Row is record
      Text  : Ada.Strings.Unbounded.Unbounded_String;
      Line  : Positive := 1;
      First : Positive := 1;
   end record;

   package Row_Vectors is new Ada.Containers.Vectors (Positive, Row);

   --  The width the rows are drawn in: the box less the room kept at its
   --  side for the scroll thumb.
   --
   --  @param Width The box's width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return Width in pixels.
   function Text_Width
     (Width       : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Natural;

   --  How many whole rows the box shows.
   --
   --  @param Height The box's height in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return Rows.
   function Rows_Shown
     (Height      : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Natural is (Height / Line_Height);

   --  The lines as the rows the box draws: a line wider than the box
   --  continues on the next row, broken after a space where the row has one
   --  and between characters where it has none. The rows of a line, joined,
   --  are the line; an empty line is an empty row.
   --
   --  @param Line_Count How many lines there are.
   --  @param Line The text of a line, 1 .. Line_Count, without its line end.
   --  @param Index Which line.
   --  @param Width The box's width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return The rows, top to bottom.
   function Wrap
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      Width       : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Row_Vectors.Vector;

   --  One place a search found: the line, and the bytes First .. Last of it
   --  (1 the line's first).
   type Match is record
      Line  : Positive := 1;
      First : Positive := 1;
      Last  : Natural := 0;
   end record;

   package Match_Vectors is new Ada.Containers.Vectors (Positive, Match);

   --  Every place Query is in the lines, whatever the case of either, top to
   --  bottom; none overlaps another. The lines are searched as they are, so
   --  a match may continue on the next row of its line.
   --
   --  @param Line_Count How many lines there are.
   --  @param Line The text of a line, 1 .. Line_Count, without its line end.
   --  @param Index Which line.
   --  @param Query What to find; "" is nowhere.
   --  @return The matches.
   function Find
     (Line_Count : Natural;
      Line       : not null access function (Index : Positive) return String;
      Query      : String)
      return Match_Vectors.Vector;

   --  The row a match begins on.
   --
   --  @param Rows The rows the lines wrapped to (Wrap).
   --  @param Found The match.
   --  @return Its row; 0 when Rows has none for it.
   function Row_Of (Rows : Row_Vectors.Vector; Found : Match) return Natural;

   --  How far the rows scroll: until the last is the box's last.
   --
   --  @param Row_Count Wrapped rows (Wrap's length).
   --  @param Has_Note Whether a note follows the last row (Draw's Note).
   --  @param Height The box's height in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return The greatest scroll offset in rows; 0 when all fits.
   function Max_Scroll
     (Row_Count   : Natural;
      Has_Note    : Boolean;
      Height      : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Natural;

   --  Draw the rows from Scroll on: each run of a row in the colour of its
   --  kind at the cell it starts in (a plain text file's row as one piece),
   --  Note as the row after the last, and a thumb at the side when there is
   --  more than the box shows. A Scroll past the end is drawn as the end.
   --
   --  @param Rectangles Rectangle commands to append the thumb to.
   --  @param Text Text commands to append the rows to.
   --  @param Clip_Width Drawable width in pixels.
   --  @param Clip_Height Drawable height in pixels.
   --  @param X The box's left edge.
   --  @param Y The box's top edge.
   --  @param Width The box's width.
   --  @param Height The box's height.
   --  @param Line_Count How many lines there are.
   --  @param Line The text of a line, 1 .. Line_Count, without its line end.
   --  @param Index Which line.
   --  @param File_Name The file's name, which tells its language.
   --  @param Scroll Rows above the first one shown.
   --  @param Note Text for a row after the last, such as that the file goes
   --    on past the preview; "" for none.
   --  @param Line_Height Text line height in pixels.
   --  @param Show_Mark False when the caller draws a scroll bar of its own.
   --  @param Matches Places to mark behind the text, in Find's order.
   --  @param Current The one of them that is outlined as well; 0 for none.
   procedure Draw
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text        : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      File_Name   : String;
      Scroll      : Natural := 0;
      Note        : String := "";
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Show_Mark   : Boolean := True;
      Matches     : Match_Vectors.Vector := Match_Vectors.Empty_Vector;
      Current     : Natural := 0);

end Guikit.Text_Preview;
