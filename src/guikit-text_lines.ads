private with Ada.Containers.Vectors;
private with Ada.Finalization;
private with System.Atomic_Counters;

with Ada.Strings.Unbounded;

with Guikit.Text_Preview;

package Guikit.Text_Lines is
   --  The lines of a text, shared on copy, with the rows they wrap to.
   --
   --  A text shown goes from the one that read it through a model and a
   --  snapshot to the frame; a copy of a List only counts the lines once more,
   --  however many they are. Lines are appended before the list is shown: an
   --  append to a shared one makes a list of its own first.

   --  A text's lines, from the top; the default value has none.
   type List is tagged private with Constant_Indexing => Element;

   --  Add a line.
   --
   --  @param Object The list to add to, at its end.
   --  @param Line The line, without its line end.
   procedure Append (Object : in out List; Line : Ada.Strings.Unbounded.Unbounded_String);

   --  Add a line that is drawn in a style of its own (Guikit.Markdown).
   --
   --  @param Object The list to add to, at its end.
   --  @param Line The line, without its line end.
   --  @param Style How it is drawn.
   procedure Append
     (Object : in out List;
      Line   : Ada.Strings.Unbounded.Unbounded_String;
      Style  : Guikit.Text_Preview.Line_Style);

   --  Leave the list empty.
   --
   --  @param Object The list.
   procedure Clear (Object : in out List);

   --  Count the lines.
   --
   --  @param Object The list.
   --  @return The number of its lines.
   function Length (Object : List) return Natural;

   --  Test whether there are any lines.
   --
   --  @param Object The list.
   --  @return Whether it has no line.
   function Is_Empty (Object : List) return Boolean is (Length (Object) = 0);

   --  One line.
   --
   --  @param Object The list.
   --  @param Index Which line, 1 .. Length (Object).
   --  @return The line.
   function Element (Object : List; Index : Positive) return Ada.Strings.Unbounded.Unbounded_String;

   --  The first line.
   --
   --  @param Object The list, not empty.
   --  @return Its first line.
   function First_Element (Object : List) return Ada.Strings.Unbounded.Unbounded_String is (Element (Object, 1));

   --  The last line.
   --
   --  @param Object The list, not empty.
   --  @return Its last line.
   function Last_Element (Object : List) return Ada.Strings.Unbounded.Unbounded_String is
     (Element (Object, Length (Object)));

   --  The line that shows a line of the source the list was formatted from.
   --
   --  @param Object The list.
   --  @param Source The source's line.
   --  @return The last line made of no later one; Source itself, held to the
   --    list, for a list without styles, and 0 for an empty list.
   function Line_Showing (Object : List; Source : Positive) return Natural;

   --  The source's line one of the list's was made of.
   --
   --  @param Object The list.
   --  @param Index Which line, 1 .. Length (Object).
   --  @return The source's line; Index itself for a list without styles.
   function Source_Of (Object : List; Index : Positive) return Positive;

   --  How one line is drawn.
   --
   --  @param Object The list.
   --  @param Index Which line, 1 .. Length (Object).
   --  @return Its style; the plain one for a line given none.
   function Style_Of (Object : List; Index : Positive) return Guikit.Text_Preview.Line_Style;

   --  The line a link within the text leads to.
   --
   --  @param Object The list.
   --  @param Anchor What the link calls it, in whatever case.
   --  @return The line; 0 when none is called that.
   function Line_Called (Object : List; Anchor : String) return Natural;

   --  Say how large a picture is: every line that stands for it has its rows
   --  then. Other lists on the same lines keep theirs.
   --
   --  @param Object The list.
   --  @param Picture The picture, as Line_Style.Picture names it.
   --  @param Width Its width in pixels.
   --  @param Height Its height in pixels.
   procedure Set_Picture_Size (Object : in out List; Picture : String; Width, Height : Positive);

   --  The rows its lines wrap to, kept with them (Guikit.Text_Preview's
   --  Kept parameters); they hold as long as any copy of the list does.
   --
   --  @param Object The list.
   --  @return Its rows; null for an empty list.
   function Rows (Object : List) return Guikit.Text_Preview.Wrapping_Access;

private

   --  Lines held.
   package Line_Vectors is new Ada.Containers.Vectors
     (Positive, Ada.Strings.Unbounded.Unbounded_String, Ada.Strings.Unbounded."=");

   --  What the copies of a list share.
   --
   --  @field Count How many lists share it.
   --  @field Lines The lines.
   --  @field Rows The rows they wrap to.
   type Payload is limited record
      Count : System.Atomic_Counters.Atomic_Counter;
      Lines : Line_Vectors.Vector;
      Rows  : aliased Guikit.Text_Preview.Wrapping;
   end record;
   --  The shared part of a list; null for an empty one.
   type Payload_Access is access Payload;

   --  A list, sharing what it holds.
   --
   --  @field Ref What it shares with its copies.
   type List is new Ada.Finalization.Controlled with record
      Ref : Payload_Access;
   end record;

   --  Count one more list.
   --
   --  @param Object The copy made.
   overriding procedure Adjust (Object : in out List);

   --  Count one less, and free what none shares any more.
   --
   --  @param Object The list that ends.
   overriding procedure Finalize (Object : in out List);

   --  Compare two texts.
   --
   --  @param Left One list.
   --  @param Right Another.
   --  @return Whether they have the same lines in the same styles.
   overriding function "=" (Left, Right : List) return Boolean;

end Guikit.Text_Lines;
