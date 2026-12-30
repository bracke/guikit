with Ada.Containers.Vectors;

with Guikit.Draw;
with Guikit.Layout;
with Guikit.Text_Preview;

package Guikit.Diff_View is
   --  Two texts side by side with what differs between them: the traditional
   --  diff and merge view. Lines that are the same stand opposite each other;
   --  a changed run is tinted on both sides, with the part of a line that
   --  differs tinted stronger; lines only one side has face a gap on the
   --  other. Between the two sides each change has two arrows, which copy it
   --  to the right or to the left.
   --
   --  The caller keeps the texts, finds the changes (a line diff such as the
   --  difflib crate's), holds the scroll offsets and carries out a copy; this
   --  aligns the lines into rows, lays them out, draws them and says what a
   --  click hit.

   --  A run of changed lines: 0-based half-open line ranges on each side,
   --  as a line diff gives them. An empty left range is lines only the
   --  right has, an empty right range lines only the left has.
   --
   --  @field Left_First First affected left line, zero based.
   --  @field Left_After Exclusive end of the left range.
   --  @field Right_First First affected right line, zero based.
   --  @field Right_After Exclusive end of the right range.
   type Change is record
      Left_First  : Natural := 0;
      Left_After  : Natural := 0;
      Right_First : Natural := 0;
      Right_After : Natural := 0;
   end record;

   --  Changed ranges in document order.
   package Change_Vectors is new Ada.Containers.Vectors (Positive, Change);

   --  What a row shows: the same line on both sides, a line that differs,
   --  or a line only one side has.
   --
   --  @enum Same Identical lines.
   --  @enum Changed Different lines aligned across both panes.
   --  @enum Left_Only Gap in the right pane.
   --  @enum Right_Only Gap in the left pane.
   type Row_Kind is (Same, Changed, Left_Only, Right_Only);

   --  One drawn row. Left and Right are 1-based line numbers, 0 where that
   --  side has a gap. Change is which change the row is part of (its index
   --  in the changes), 0 for a row that is the same on both sides.
   --
   --  @field Kind Comparison result for the aligned pair.
   --  @field Left One-based left line or zero for a gap.
   --  @field Right One-based right line or zero for a gap.
   --  @field Change Change index or zero for equal lines.
   type Row is record
      Kind   : Row_Kind := Same;
      Left   : Natural := 0;
      Right  : Natural := 0;
      Change : Natural := 0;
      --  The first row of its change: where the change's arrows are drawn.
      Leads  : Boolean := False;
   end record;

   --  Display rows in order from the top of the document.
   package Row_Vectors is new Ada.Containers.Vectors (Positive, Row);

   --  The two texts' lines aligned into rows.
   --
   --  @param Left_Count Lines of the left text.
   --  @param Right_Count Lines of the right text.
   --  @param Changes The changed runs, in order.
   --  @return The rows, top to bottom.
   function Rows_Of
     (Left_Count  : Natural;
      Right_Count : Natural;
      Changes     : Change_Vectors.Vector)
      return Row_Vectors.Vector;

   --  Locate the first aligned row belonging to a change.
   --
   --  @param Rows The aligned rows.
   --  @param Change Which change.
   --  @return The index of the change's first row, 0 when there is none.
   function First_Row_Of
     (Rows   : Row_Vectors.Vector;
      Change : Positive)
      return Natural;

   --  Where the parts of the view are, in pixels. Each side is a column of
   --  line numbers (Gutter_Width wide) followed by its text.
   --
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Width in pixels.
   --  @field Height Height in pixels.
   --  @field Gutter_Width Horizontal space reserved for line numbers in pixels.
   --  @field Left_X Left edge of the left pane in pixels.
   --  @field Right_X Left edge of the right pane in pixels.
   --  @field Side_Width Width of the individual text pane in pixels.
   --  @field Middle_X Left edge of the merge controls in pixels.
   --  @field Middle_Width Width of the merge controls in pixels.
   --  @field Bar_X Left edge of the scrollbar in pixels.
   --  @field Bar_Width Width of the scrollbar in pixels.
   --  @field Rows_Shown Number of complete rows visible at once.
   --  @field Columns Text columns available per pane.
   type View_Layout is record
      X            : Natural := 0;
      Y            : Natural := 0;
      Width        : Natural := 0;
      Height       : Natural := 0;
      Gutter_Width : Natural := 0;
      Left_X       : Natural := 0;
      Right_X      : Natural := 0;
      Side_Width   : Natural := 0;
      Middle_X     : Natural := 0;
      Middle_Width : Natural := 0;
      Bar_X        : Natural := 0;
      Bar_Width    : Natural := 0;
      Rows_Shown   : Natural := 0;
      Columns      : Natural := 0;
   end record;

   --  Divide the view into two text panes, gutters, merge controls and a scrollbar.
   --
   --  @param X The view's left edge.
   --  @param Y The view's top edge.
   --  @param Width The view's width.
   --  @param Height The view's height.
   --  @param Left_Count Lines of the left text (sizes the line numbers).
   --  @param Right_Count Lines of the right text.
   --  @param Line_Height Text line height in pixels.
   --  @return Where the view's parts are.
   function Layout_Of
     (X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Left_Count  : Natural;
      Right_Count : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return View_Layout;

   --  Compute the greatest offset that keeps the last page filled.
   --
   --  @param Row_Count How many rows there are.
   --  @param Layout The view's layout.
   --  @return The greatest scroll offset in rows; 0 when all fits.
   function Max_Scroll
     (Row_Count : Natural;
      Layout    : View_Layout)
      return Natural;

   --  The scroll offset that shows a row a few rows below the top, as a
   --  jump to a change wants it.
   --
   --  @param Row The row to show.
   --  @param Row_Count How many rows there are.
   --  @param Layout The view's layout.
   --  @return The scroll offset in rows.
   function Scroll_To_Show
     (Row       : Positive;
      Row_Count : Natural;
      Layout    : View_Layout)
      return Natural;

   --  The scrollbar's thumb: along a track from the view's top, as long as
   --  the rows shown, at Bar_X.
   --
   --  @param Row_Count How many rows there are.
   --  @param Layout The view's layout.
   --  @param Scroll Rows above the first one shown.
   --  @param Line_Height Text line height in pixels.
   --  @return The thumb, of no length when all fits.
   function Thumb_Of
     (Row_Count   : Natural;
      Layout      : View_Layout;
      Scroll      : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Guikit.Layout.Scrollbar_Thumb;

   --  The scroll offset that puts the scrollbar's thumb where it is dragged
   --  to.
   --
   --  @param Row_Count How many rows there are.
   --  @param Layout The view's layout.
   --  @param Thumb_Top The thumb's top in pixels from the track's; one past
   --    either end is that end.
   --  @param Line_Height Text line height in pixels.
   --  @return The scroll offset in rows.
   function Scroll_At
     (Row_Count   : Natural;
      Layout      : View_Layout;
      Thumb_Top   : Integer;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Natural;

   --  What a point in the view is on: nothing, a row, or one of a change's
   --  two arrows.
   --
   --  @enum No_Hit Outside the interactive area.
   --  @enum Row_Hit Pointer over an aligned row.
   --  @enum Copy_To_Right_Hit Apply the left change to the right text.
   --  @enum Copy_To_Left_Hit Apply the right change to the left text.
   type Hit_Kind is (No_Hit, Row_Hit, Copy_To_Right_Hit, Copy_To_Left_Hit);

   --  Result of testing a pointer position against the aligned rows and merge controls.
   --
   --  @field Kind Control under the pointer.
   --  @field Row Aligned row index.
   --  @field Change Change targeted by the merge arrow.
   type Hit is record
      Kind   : Hit_Kind := No_Hit;
      Row    : Natural := 0;
      Change : Natural := 0;
   end record;

   --  Identify the row or merge arrow under the pointer.
   --
   --  @param Layout The view's layout.
   --  @param Rows The aligned rows.
   --  @param Scroll Rows above the first one shown.
   --  @param Pointer_X The point's x.
   --  @param Pointer_Y The point's y.
   --  @param Line_Height Text line height in pixels.
   --  @return What the point is on.
   function Hit_Test
     (Layout      : View_Layout;
      Rows        : Row_Vectors.Vector;
      Scroll      : Natural;
      Pointer_X   : Integer;
      Pointer_Y   : Integer;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Hit;

   --  A line without its line end.
   --
   --  @param Line A line of text.
   --  @return What it holds, tabs kept.
   function Line_Content (Line : String) return String;

   --  A line as it is drawn: without its line end, each tab widened to the
   --  next tab stop.
   --
   --  @param Line A line of text.
   --  @return The text to draw.
   function Shown_Text (Line : String) return String;

   --  One place a search found: a row, a side, and the cells First ..
   --  After - 1 of that side's shown text (0 its first).
   --
   --  @field Row Aligned row containing the match.
   --  @field On_Right True for the right pane.
   --  @field First First matching display cell.
   --  @field After First cell beyond the match.
   type Match is record
      Row      : Positive := 1;
      On_Right : Boolean := False;
      First    : Natural := 0;
      After    : Natural := 0;
   end record;

   --  Non-overlapping search results in document order.
   package Match_Vectors is new Ada.Containers.Vectors (Positive, Match);

   --  No search.
   No_Matches : constant Match_Vectors.Vector := Match_Vectors.Empty_Vector;

   --  Every place Query is in either side's text as it is shown, whatever
   --  the case of either: top to bottom, in a row the left side's first.
   --
   --  @param Rows The aligned rows.
   --  @param Left_Line The left text's line, 1-based, with or without its
   --    line end.
   --  @param Right_Line The right text's line, likewise.
   --  @param Index Which line.
   --  @param Query What to find; nothing finds nothing.
   --  @return Where it is.
   function Find
     (Rows       : Row_Vectors.Vector;
      Left_Line  : not null access function (Index : Positive) return String;
      Right_Line : not null access function (Index : Positive) return String;
      Query      : String)
      return Match_Vectors.Vector;

   --  Every place the caller's own search finds in either side's text as it
   --  is shown, in the same order.
   --
   --  @param Rows The aligned rows.
   --  @param Left_Line The left text's line, 1-based, with or without its
   --    line end.
   --  @param Right_Line The right text's line, likewise.
   --  @param Next Finds the next place in a line, as for
   --    Guikit.Text_Preview.Find.
   --  @param Index Which line.
   --  @param Content The line's text.
   --  @param From The byte to search from.
   --  @param First The first byte found.
   --  @param Last The last byte found.
   --  @return Where it is.
   function Find
     (Rows       : Row_Vectors.Vector;
      Left_Line  : not null access function (Index : Positive) return String;
      Right_Line : not null access function (Index : Positive) return String;
      Next       : not null access procedure
                     (Content : String; From : Positive; First : out Positive; Last : out Natural))
      return Match_Vectors.Vector;

   --  The cells to cut off each side's left so that a match is seen: as many
   --  as now while it is.
   --
   --  @param Found The match.
   --  @param Layout The view's layout.
   --  @param Column_Scroll Cells cut off now.
   --  @return Cells to cut off.
   function Column_Scroll_To_Show
     (Found         : Match;
      Layout        : View_Layout;
      Column_Scroll : Natural)
      return Natural;

   --  The place in one side's text a pointer is at: between the two
   --  characters it is nearest, as Draw lays them out. Above the view it is
   --  on the first row shown and below it on the last; on a gap, and under
   --  the text's end, at the end of the line above.
   --
   --  @param Layout The view's layout.
   --  @param Rows The aligned rows.
   --  @param Line That side's line, 1-based, with or without its line end.
   --  @param Index Which line.
   --  @param On_Right Whether it is the right side.
   --  @param Scroll Rows above the first one shown.
   --  @param Column_Scroll Character cells cut off each side's left.
   --  @param Pointer_X The pointer's x.
   --  @param Pointer_Y The pointer's y.
   --  @param Line_Height Text line height in pixels.
   --  @return The place, by the bytes of the line as it is, tabs one each.
   function Place_At
     (Layout        : View_Layout;
      Rows          : Row_Vectors.Vector;
      Line          : not null access function (Index : Positive) return String;
      On_Right      : Boolean;
      Scroll        : Natural;
      Column_Scroll : Natural;
      Pointer_X     : Integer;
      Pointer_Y     : Integer;
      Line_Height   : Positive := Guikit.Layout.Reference_Line_Height)
      return Guikit.Text_Preview.Place;

   --  Draw the rows from Scroll on. A Scroll past the end is drawn as the
   --  end.
   --
   --  @param Rectangles Rectangle commands to append to.
   --  @param Triangles Triangle commands to append the arrows to.
   --  @param Text Text commands to append to.
   --  @param Clip_Width Drawable width in pixels.
   --  @param Clip_Height Drawable height in pixels.
   --  @param Layout The view's layout.
   --  @param Rows The aligned rows.
   --  @param Left_Line The left text's line, 1-based, with or without its
   --    line end.
   --  @param Right_Line The right text's line, likewise.
   --  @param Index Which line.
   --  @param Scroll Rows above the first one shown.
   --  @param Column_Scroll Character cells cut off each side's left.
   --  @param Current_Change The change the view is at, marked in the
   --    middle; 0 for none.
   --  @param Line_Height Text line height in pixels.
   --  @param Matches What a search found, as Find orders it, marked behind
   --    the text.
   --  @param Current_Match The match the search is at, framed; 0 for none.
   --  @param Selected What is selected of one side, as Place_At places it.
   --  @param Selected_On_Right Whether that is the right side.
   procedure Draw
     (Rectangles     : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Triangles      : in out Guikit.Draw.Triangle_Command_Vectors.Vector;
      Text           : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width     : Natural;
      Clip_Height    : Natural;
      Layout         : View_Layout;
      Rows           : Row_Vectors.Vector;
      Left_Line      : not null access function (Index : Positive) return String;
      Right_Line     : not null access function (Index : Positive) return String;
      Scroll         : Natural := 0;
      Column_Scroll  : Natural := 0;
      Current_Change : Natural := 0;
      Line_Height    : Positive := Guikit.Layout.Reference_Line_Height;
      Matches        : Match_Vectors.Vector := No_Matches;
      Current_Match  : Natural := 0;
      Selected       : Guikit.Text_Preview.Selection := Guikit.Text_Preview.No_Selection;
      Selected_On_Right : Boolean := False);

end Guikit.Diff_View;
