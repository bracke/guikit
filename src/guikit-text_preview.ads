with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

with Guikit.Code_Highlight;
with Guikit.Draw;
with Guikit.Layout;

package Guikit.Text_Preview is
   --  A read-only preview of a text file in a box: its lines wrapped to the
   --  box's width, scrolled by whole rows, and coloured as the source the
   --  file's name says it is (Guikit.Code_Highlight). The caller keeps the
   --  lines and the scroll offset; this wraps, measures and draws.

   --  One drawn row: its text, the line it is part of, and where in that
   --  line (a byte index) it starts.
   --
   --  @field Text Text displayed on this wrapped row.
   --  @field Line One-based source line number.
   --  @field First One-based starting byte in the source line.
   type Row is record
      Text  : Ada.Strings.Unbounded.Unbounded_String;
      Line  : Positive := 1;
      First : Positive := 1;
   end record;

   --  Display rows in order from the top of the document.
   package Row_Vectors is new Ada.Containers.Vectors (Positive, Row);

   --  How a part of a formatted line is drawn: its bytes First .. Last.
   --
   --  @field First One-based first byte in the line.
   --  @field Last Inclusive final byte.
   --  @field Color Its color.
   --  @field Bold Drawn bold.
   --  @field Italic Drawn slanted.
   --  @field Struck Struck through.
   --  @field Underlined With a line under it, as a link.
   --  @field Shaded On the ground code stands on.
   --  @field Target Where a link leads, as the text has it; "" for no link.
   type Styled_Run is record
      First      : Positive := 1;
      Last       : Natural := 0;
      Color      : Guikit.Draw.Render_Color := Guikit.Draw.Syntax_Text_Color;
      Bold       : Boolean := False;
      Italic     : Boolean := False;
      Struck     : Boolean := False;
      Underlined : Boolean := False;
      Shaded     : Boolean := False;
      Target     : Ada.Strings.Unbounded.Unbounded_String;
   end record;

   --  The parts of a line, in order, none overlapping another.
   package Styled_Run_Vectors is new Ada.Containers.Vectors (Positive, Styled_Run);

   --  A line across the text: none, in place of a line's text, or under it.
   --
   --  @enum No_Rule Only text.
   --  @enum Rule_Through Only the rule: the line's text is empty.
   --  @enum Rule_Below A rule at the foot of the line's last row.
   type Line_Rule is (No_Rule, Rule_Through, Rule_Below);

   --  How a line of a formatted text is drawn (Guikit.Markdown). What is not
   --  part of a run is plain text. None of it is in the line's text, which
   --  is searched, selected and copied as it is.
   --
   --  @field Runs The line's parts that are drawn otherwise than plain.
   --  @field Large A heading's: drawn in the larger size
   --    (Large_Line_Height), a row of it taking two of the others'.
   --  @field Indent Cells left free before its first row.
   --  @field Hang Further cells left free before the rows it goes on in.
   --  @field Bars How many bars stand at its left, a quotation's, two cells
   --    apart.
   --  @field Bars_From The cell the first of them is in.
   --  @field Shaded The whole of it stands on the ground code stands on.
   --  @field Rule A rule across the text.
   --  @field Source The source's line it was made of, or the first of them.
   --  @field Anchor What a link within the text calls the line, a heading's.
   --  @field Picture The picture the line stands for, as the text names it;
   --    "" for none. The line's text, what the picture is of, is drawn until
   --    the picture's size is known, and the picture's place is kept then.
   --  @field Picture_Asked How wide the text wants it; 0 for its own width.
   --  @field Picture_Width Its own width in pixels; 0 until it is known.
   --  @field Picture_Height Its own height.
   type Line_Style is record
      Runs      : Styled_Run_Vectors.Vector;
      Large     : Boolean := False;
      Indent    : Natural := 0;
      Hang      : Natural := 0;
      Bars      : Natural := 0;
      Bars_From : Natural := 0;
      Shaded    : Boolean := False;
      Rule      : Line_Rule := No_Rule;
      Source    : Positive := 1;
      Anchor    : Ada.Strings.Unbounded.Unbounded_String;
      Picture   : Ada.Strings.Unbounded.Unbounded_String;
      Picture_Asked  : Natural := 0;
      Picture_Width  : Natural := 0;
      Picture_Height : Natural := 0;
   end record;

   --  The line height a Large line is drawn at beside text of Line_Height:
   --  the size the renderer given for it (Guikit.Text.Build_Glyphs' Large)
   --  is loaded at, with that height's Guikit.Layout.Caret_Advance_Width as
   --  its cell.
   --
   --  @param Line_Height The text's line height in pixels.
   --  @return The larger line height.
   function Large_Line_Height (Line_Height : Positive) return Positive is
     (Guikit.Layout.Saturating_Multiply (Line_Height, 3) / 2);

   --  The rows a text wraps to, kept from one frame to the next: a long
   --  text's are then worked out once for a width, not for every scroll
   --  step. One is of one text, whose lines never change, and is used by
   --  one task at a time.
   type Wrapping is limited private;

   --  A text's kept rows; null where none are kept.
   type Wrapping_Access is access all Wrapping;

   --  Have one line of a text drawn in a style of its own, from before the
   --  text is first wrapped. Rows kept with styles are drawn by them, not
   --  by the file's name.
   --
   --  @param Kept The text's rows.
   --  @param Line Which line.
   --  @param Style How it is drawn.
   procedure Set_Style (Kept : in out Wrapping; Line : Positive; Style : Line_Style);

   --  Give another text's rows the same styles.
   --
   --  @param From The rows that have them.
   --  @param To The rows that get them.
   procedure Copy_Styles (From : Wrapping; To : in out Wrapping);

   --  Whether two texts' lines are drawn in the same styles.
   --
   --  @param Left One text's rows.
   --  @param Right Another's.
   --  @return Whether they are.
   function Same_Styles (Left, Right : Wrapping) return Boolean;

   --  The source's line a line was made of.
   --
   --  @param Kept The text's rows.
   --  @param Line Which line.
   --  @return Its style's Source; Line itself for a text without styles.
   function Source_Of (Kept : Wrapping; Line : Positive) return Positive;

   --  How a line is drawn.
   --
   --  @param Kept The text's rows.
   --  @param Line Which line.
   --  @return Its style; the plain one for a line given none.
   function Style_Of (Kept : Wrapping; Line : Positive) return Line_Style;

   --  The line a row is of, as the text was last wrapped.
   --
   --  @param Kept The text's rows; null for none.
   --  @param Row Which row, from 1.
   --  @return The line; 0 where there is no such row.
   function Line_At_Row (Kept : Wrapping_Access; Row : Positive) return Natural;

   --  How many rows the lines wrap to.
   --
   --  @param Line_Count How many lines there are.
   --  @param Line The text of a line, 1 .. Line_Count, without its line end.
   --  @param Index Which line.
   --  @param Width The box's width.
   --  @param Line_Height Text line height in pixels.
   --  @param Kept The text's own rows, when they are kept.
   --  @return The rows' number.
   function Row_Count
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      Width       : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Kept        : Wrapping_Access := null)
      return Natural;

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

   --  The room the lines' numbers take at the left of the text, a cell of
   --  space after them included. A caller that shows them gives Wrap,
   --  Place_At and Draw the box that is left beside them.
   --
   --  @param Line_Count How many lines there are.
   --  @param Width The width of the box and the numbers together, in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return Width in pixels; 0, no numbers, where they would take more
   --    than a third of Width.
   function Numbers_Width
     (Line_Count  : Natural;
      Width       : Natural;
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
   --
   --  @field Line One-based source line number.
   --  @field First One-based starting byte in the source line.
   --  @field Last Inclusive final byte in the source line.
   type Match is record
      Line  : Positive := 1;
      First : Positive := 1;
      Last  : Natural := 0;
   end record;

   --  Non-overlapping search results in document order.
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

   --  Every place the caller's own search finds in the lines (an expression's
   --  matches, say), top to bottom; none overlaps another.
   --
   --  @param Line_Count How many lines there are.
   --  @param Line The text of a line, 1 .. Line_Count, without its line end.
   --  @param Next Finds the next place in a line, Content: its bytes First ..
   --    Last, counted from 1, none before byte From. Last before First is no
   --    further one.
   --  @param Index Which line.
   --  @param Content The line's text.
   --  @param From The byte to search from.
   --  @param First The first byte found.
   --  @param Last The last byte found.
   --  @return The matches.
   function Find
     (Line_Count : Natural;
      Line       : not null access function (Index : Positive) return String;
      Next       : not null access procedure
                     (Content : String; From : Positive; First : out Positive; Last : out Natural))
      return Match_Vectors.Vector;

   --  The row a match begins on.
   --
   --  @param Rows The rows the lines wrapped to (Wrap).
   --  @param Found The match.
   --  @return Its row; 0 when Rows has none for it.
   function Row_Of (Rows : Row_Vectors.Vector; Found : Match) return Natural;

   --  The row a match begins on, without the rows' texts being made.
   --
   --  @param Line_Count How many lines there are.
   --  @param Line The text of a line, 1 .. Line_Count, without its line end.
   --  @param Index Which line.
   --  @param Width The box's width.
   --  @param Found The match.
   --  @param Line_Height Text line height in pixels.
   --  @param Kept The text's own rows, when they are kept.
   --  @return Its row, from 1; 0 when the text has no such line.
   function Row_Of
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      Width       : Natural;
      Found       : Match;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Kept        : Wrapping_Access := null)
      return Natural;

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

   --  A place between two characters of the text: before the byte Byte of a
   --  line, or after its last one when Byte is one past it.
   --
   --  @field Line One-based source line.
   --  @field Byte One-based insertion byte, possibly one past the line.
   type Place is record
      Line : Positive := 1;
      Byte : Positive := 1;
   end record;

   --  Compare insertion points in logical document order.
   --
   --  @param Left A place.
   --  @param Right Another.
   --  @return True when Left comes first in the text.
   function "<" (Left, Right : Place) return Boolean is
     (Left.Line < Right.Line or else (Left.Line = Right.Line and then Left.Byte < Right.Byte));

   --  What is selected of the text: from From up to To, which is not before
   --  it. Nothing is when they are one place.
   --
   --  @field From First insertion point included.
   --  @field To Exclusive end of the selected text.
   type Selection is record
      From : Place;
      To   : Place;
   end record;

   --  Nothing selected.
   No_Selection : constant Selection := (others => <>);

   --  The place a pointer over the box is at: between the two characters it
   --  is nearest, as Draw lays them out. Above the box it is on the first row
   --  shown and below it on the last; under the text's end, at its end.
   --
   --  @param Line_Count How many lines there are.
   --  @param Line The text of a line, 1 .. Line_Count, without its line end.
   --  @param Index Which line.
   --  @param File_Name The file's name, as Draw is given it.
   --  @param X The pointer, in pixels from the box's left edge.
   --  @param Y The pointer, in pixels from its top edge.
   --  @param Width The box's width.
   --  @param Height The box's height.
   --  @param Scroll Rows above the first one shown.
   --  @param Has_Note Whether a note follows the last row (Draw's Note).
   --  @param Line_Height Text line height in pixels.
   --  @param Kept The text's own rows, when they are kept.
   --  @return The place.
   function Place_At
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      File_Name   : String;
      X           : Integer;
      Y           : Integer;
      Width       : Natural;
      Height      : Natural;
      Scroll      : Natural;
      Has_Note    : Boolean;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Kept        : Wrapping_Access := null)
      return Place;

   --  Where the link a pointer is on leads, unlike Place_At only when it is on
   --  the link's own text or picture.
   --
   --  @param Line_Count How many lines there are.
   --  @param Line The text of a line, 1 .. Line_Count, without its line end.
   --  @param Index Which line.
   --  @param X The pointer, in pixels from the box's left edge.
   --  @param Y The pointer, in pixels from its top edge.
   --  @param Width The box's width.
   --  @param Height The box's height.
   --  @param Scroll Rows above the first one shown.
   --  @param Has_Note Whether a note follows the last row (Draw's Note).
   --  @param Line_Height Text line height in pixels.
   --  @param Kept The text's own rows, which have its styles.
   --  @return The link's Target; "" for no link.
   function Link_At
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      X           : Integer;
      Y           : Integer;
      Width       : Natural;
      Height      : Natural;
      Scroll      : Natural;
      Has_Note    : Boolean;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Kept        : Wrapping_Access := null)
      return String;

   --  Where a picture in the text is to be drawn: an icon command's fields.
   --
   --  @field Line The line that stands for it.
   --  @field X Its left edge, from the box's.
   --  @field Y The top edge of what shows of it, from the box's.
   --  @field Width How wide it is drawn.
   --  @field Height How high all of it is.
   --  @field Skip_Top The pixels of Height above the box.
   --  @field Bottom The row of the box it stops at, from the box's top edge.
   type Picture_Place is record
      Line     : Positive := 1;
      X        : Natural := 0;
      Y        : Natural := 0;
      Width    : Natural := 0;
      Height   : Natural := 0;
      Skip_Top : Natural := 0;
      Bottom   : Natural := 0;
   end record;

   --  Places of pictures, from the top.
   package Picture_Place_Vectors is new Ada.Containers.Vectors (Positive, Picture_Place);

   --  The pictures in the rows Draw draws: it leaves their places free, as
   --  whoever calls it has their pixels.
   --
   --  @param Line_Count How many lines there are.
   --  @param Line The text of a line, 1 .. Line_Count, without its line end.
   --  @param Index Which line.
   --  @param Width The box's width.
   --  @param Height The box's height.
   --  @param Scroll Rows above the first one shown.
   --  @param Has_Note Whether a note follows the last row (Draw's Note).
   --  @param Line_Height Text line height in pixels.
   --  @param Kept The text's own rows, which have its styles.
   --  @return Their places.
   function Pictures_Shown
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      Width       : Natural;
      Height      : Natural;
      Scroll      : Natural;
      Has_Note    : Boolean;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Kept        : Wrapping_Access := null)
      return Picture_Place_Vectors.Vector;

   --  The word of a line at a byte, for a double click: the letters, digits
   --  and underscores around it (every character past ASCII counts as a
   --  letter); between words, the spaces there, or the one other character.
   --
   --  @param Content The line.
   --  @param Byte A place in it, as Place.Byte: the character after it, or
   --    the one before when only that is of a word.
   --  @return The word, on line 1; nothing in an empty line.
   function Word_At (Content : String; Byte : Positive) return Selection;

   --  What is selected, as text.
   --
   --  @param Line_Count How many lines there are.
   --  @param Line The text of a line, 1 .. Line_Count, without its line end.
   --  @param Index Which line.
   --  @param Selected What is selected; what lies past the text is left out.
   --  @param Line_Break What to put between two lines.
   --  @return The text, a line wrapped to the box still being one line.
   function Selected_Text
     (Line_Count : Natural;
      Line       : not null access function (Index : Positive) return String;
      Selected   : Selection;
      Line_Break : String := [1 => ASCII.LF])
      return String;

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
   --  @param Selected What is selected, marked behind the matches.
   --  @param Numbers The room left of X for the lines' numbers
   --    (Numbers_Width), each beside its line's first row; 0 for none.
   --  @param First_Number The first line's number: more than 1 where the
   --    lines are a part of a longer text.
   --  @param Kept The text's own rows, when they are kept.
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
      Current     : Natural := 0;
      Selected    : Selection := No_Selection;
      Numbers     : Natural := 0;
      First_Number : Positive := 1;
      Kept        : Wrapping_Access := null);

   --  The colour a highlighted run is drawn in.
   --
   --  @param Kind What the run is.
   --  @return Its colour.
   function Color_Of (Kind : Guikit.Code_Highlight.Token_Kind) return Guikit.Draw.Render_Color is
     (case Kind is
         when Guikit.Code_Highlight.Plain        => Guikit.Draw.Syntax_Text_Color,
         when Guikit.Code_Highlight.Keyword      => Guikit.Draw.Syntax_Keyword_Color,
         when Guikit.Code_Highlight.Comment      => Guikit.Draw.Syntax_Comment_Color,
         when Guikit.Code_Highlight.Text_Literal => Guikit.Draw.Syntax_Literal_Color,
         when Guikit.Code_Highlight.Number       => Guikit.Draw.Syntax_Number_Color,
         when Guikit.Code_Highlight.Tag          => Guikit.Draw.Syntax_Tag_Color,
         when Guikit.Code_Highlight.Failure      => Guikit.Draw.Syntax_Failure_Color,
         when Guikit.Code_Highlight.Caution      => Guikit.Draw.Syntax_Caution_Color);

private

   --  A row of the box: a whole one, a half of a large line's, or one a
   --  picture is drawn across.
   --
   --  @enum Whole A row of its own.
   --  @enum Upper The first of two a large line's row takes.
   --  @enum Lower The second.
   --  @enum Pictured One of a picture's.
   type Row_Part is (Whole, Upper, Lower, Pictured);

   --  Where a row stands in the text.
   --
   --  @field Line The line.
   --  @field First The row's first byte in it.
   --  @field Last Its last byte.
   --  @field Part What of a large line's row it is.
   --  @field Above How many of the picture's rows are above it.
   type Row_Place is record
      Line  : Positive := 1;
      First : Positive := 1;
      Last  : Natural := 0;
      Part  : Row_Part := Whole;
      Above : Natural := 0;
   end record;

   --  The rows from the top.
   package Row_Place_Vectors is new Ada.Containers.Vectors (Positive, Row_Place);

   --  What lines leave open for the next, a comment or a string.
   package State_Vectors is new Ada.Containers.Vectors
     (Positive, Guikit.Code_Highlight.Line_State, Guikit.Code_Highlight."=");

   --  The lines' styles.
   package Line_Style_Vectors is new Ada.Containers.Vectors (Positive, Line_Style);

   --  A text's rows, for one width.
   --
   --  @field Columns The box's columns the rows are for; 0 until they are
   --    worked out.
   --  @field Width The box's width in pixels they are for, where lines have
   --    styles, which place them by more than columns.
   --  @field Line_Height The line height they are for, likewise: a picture
   --    takes as many rows as it is high.
   --  @field Line_Count The text's lines they are for.
   --  @field Rows Where each row stands.
   --  @field States What each line leaves open for the next, as far as it
   --    was needed.
   --  @field Styles The lines' styles; empty for a text drawn as source.
   type Wrapping is limited record
      Columns    : Natural := 0;
      Width      : Natural := 0;
      Line_Height : Natural := 0;
      Line_Count : Natural := 0;
      Rows       : Row_Place_Vectors.Vector;
      States     : State_Vectors.Vector;
      Styles     : Line_Style_Vectors.Vector;
   end record;

end Guikit.Text_Preview;
