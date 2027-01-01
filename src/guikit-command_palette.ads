with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

with Guikit.Draw;
with Guikit.Input;
with Guikit.Palette;
with Guikit.Scroll_Bars;
with Guikit.Shared_Bytes;
with Guikit.Text_Fields;

package Guikit.Command_Palette is
   --  A stateful, searchable command-palette component built on top of the pure
   --  guikit widget/layout/search tiers. The caller supplies a list of commands and
   --  feeds it input events (typing, navigation, clicks); the component owns the
   --  query, selection and scroll state, filters + ranks with Guikit.Palette, keeps
   --  the selection visible, and renders itself (panel, search box, result rows,
   --  optional icons/shortcuts, scrollbar) into draw-command vectors. It returns the
   --  chosen command's opaque Id; the caller decides what that means and acts on it.
   --
   --  This is a higher, *stateful* tier than Guikit.Widgets — the widgets stay pure;
   --  this bundles them for the common "filter a list, pick one" case.

   --  Variable-length UTF-8 text retained by the control.
   subtype UString is Ada.Strings.Unbounded.Unbounded_String;

   --  Optional per-command icon, as a row-major RGBA bitmap (Width = 0 means the
   --  command has no icon). Fed through the guikit icon-atlas bitmap path.
   --
   --  @field Width Bitmap width in pixels, zero for no icon.
   --  @field Height Bitmap height in pixels.
   type Command_Icon is record
      Width  : Natural := 0;
      Height : Natural := 0;
      --  Shared, so a command list rebuilt each frame does not copy it.
      Pixels : Guikit.Shared_Bytes.Bytes;
   end record;

   --  Empty bitmap for a command displayed without an icon.
   No_Icon : constant Command_Icon := (Width => 0, Height => 0, Pixels => <>);

   --  One selectable command. Id is opaque to the component and returned on
   --  selection. Identifier/Label/Description/Shortcut are searched (per the
   --  Guikit.Palette field weighting); Label/Description/Shortcut are also shown.
   --
   --  @field Id Opaque result returned to the caller.
   --  @field Identifier Searchable command name.
   --  @field Label Primary caption.
   --  @field Description Explanatory text included in searches.
   --  @field Shortcut Displayed key binding.
   --  @field Enabled Whether the user may invoke the command.
   --  @field Icon Optional bitmap beside the caption.
   type Command is record
      Id          : Natural := 0;
      Identifier  : UString;
      Label       : UString;
      Description : UString;
      Shortcut    : UString;
      Enabled     : Boolean := True;
      Icon        : Command_Icon := No_Icon;
   end record;

   --  Commands in the order supplied before filtering and ranking.
   package Command_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Command);

   --  Presentation and behaviour options that span the consumers: the launcher
   --  (icons, full window, clamp navigation) and a files-style overlay (shortcuts,
   --  drop shadow, wrap-around navigation).
   --
   --  @field Line_Height Height of one text line in pixels.
   type Configuration is record
      Line_Height    : Positive := 20;
      Show_Icons     : Boolean  := False;  --  draw a left icon gutter
      Show_Shortcuts : Boolean  := False;  --  draw a right-aligned shortcut column
      Overlay        : Boolean  := False;  --  drop shadow + close button (floating)
      Wrap_Selection : Boolean  := False;  --  navigation wraps at the ends
      --  False: every command shown as given, in order, whatever the query
      --  (a prompt whose rows the caller builds from what was typed).
      Filter         : Boolean  := True;
      --  What is typed is a secret: each of its bytes is shown, and told a screen
      --  reader, as a star.
      Hidden         : Boolean  := False;
      Placeholder    : UString;            --  shown in the search box when empty
      Empty_State    : UString;            --  shown when no command matches
      Title          : UString;            --  panel heading (empty = no title row)
      --  The overlay close button's accessible name; the caller supplies the
      --  localized word.
      Close_Label    : UString := Ada.Strings.Unbounded.To_Unbounded_String ("Close");
   end record;

   --  Query, matching commands, selection and scroll state of one command palette.
   type Palette is private;

   --  Replace the presentation/behaviour configuration.
   --
   --  @param P Palette to update.
   --  @param Config New configuration.
   procedure Set_Configuration (P : in out Palette; Config : Configuration);

   --  Name the result rows' list for a screen reader (Build_Frame wraps the
   --  rows in a list node): the caller supplies the localized word, such as
   --  "Applications". Empty, the default, names the list with the Title.
   --
   --  @param P Palette to update.
   --  @param Name The list's accessible name.
   procedure Set_Results_Name (P : in out Palette; Name : String);

   --  Set how the search folds case (Guikit.Palette.Search): null, the
   --  default, keeps the toolkit's ASCII and Latin-1 folding; an application
   --  with locale data supplies its full Unicode folding. Another folding
   --  ranks the commands anew.
   --
   --  @param P Palette to update.
   --  @param Fold The case folding the search applies.
   procedure Set_Folding (P : in out Palette; Fold : Guikit.Palette.Fold_Function);

   --  Replace the command list and re-clamp the selection to the new results.
   --
   --  @param P Palette to update.
   --  @param Commands New command list.
   procedure Set_Commands (P : in out Palette; Commands : Command_Vectors.Vector);

   --  Give every command whose Id is Id a new icon, leaving the query, the
   --  ranking, the selection and the scroll as they are: for icons that are
   --  decoded after the list is shown, which Set_Commands would re-rank for
   --  nothing. Linear in the number of commands.
   --
   --  @param P Palette to update.
   --  @param Id The command's Id, as given in Set_Commands.
   --  @param Icon Its icon (No_Icon to take one away).
   procedure Set_Icon (P : in out Palette; Id : Natural; Icon : Command_Icon);

   --  The largest size a row draws its icon at, for text of Line_Height: an
   --  icon decoded at this size is only ever scaled down, never stretched.
   --
   --  @param Line_Height The line height the palette is drawn with.
   --  @return The icon column's width in pixels.
   function Icon_Size (Line_Height : Positive) return Positive;

   --  Type text into the query: at its caret, which is the query's end until
   --  Select_Query puts it elsewhere, in place of the text selected there.
   --  Resets the selection to the first result.
   --
   --  @param P Palette to update.
   --  @param Text UTF-8 text to insert.
   procedure Insert (P : in out Palette; Text : String);

   --  Delete the query's selected text, else the character before its caret
   --  -- a whole UTF-8 character with any
   --  combining marks after it, by Guikit.Utf8.Editing's rule -- or, By_Word,
   --  back to the start of the last word, and reset the selection.
   --
   --  @param P Palette to update.
   --  @param By_Word Whether to delete a word (Ctrl+Backspace), not a character.
   procedure Backspace (P : in out Palette; By_Word : Boolean := False);

   --  Insert pasted text into the query, as Insert does: its first line only (the query is one
   --  line, and a pasted list must not become one run-on query), without
   --  control characters. Nothing happens for text with none left.
   --
   --  @param P Palette to update.
   --  @param Text The clipboard's text, UTF-8.
   procedure Paste (P : in out Palette; Text : String);

   --  Apply a key to the palette, as every palette takes keys: with no
   --  modifier, the arrows step the highlight (Left and Right as Up and
   --  Down: the query has no caret to move), Home and End go to the first
   --  and last result, Page Up and Page Down by a page (Guikit.Input.
   --  Grid_Navigation_Of); Backspace deletes a character, Ctrl+Backspace a
   --  word. Enter, Escape and anything else are the caller's.
   --
   --  @param P Palette to update.
   --  @param Key The key pressed.
   --  @param Modifiers The modifiers held.
   --  @return True when the key was the palette's.
   function Handle_Key
     (P         : in out Palette;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Boolean;

   --  Replace the whole query (e.g. from a controller's own text editing) and
   --  reset the selection.
   --
   --  @param P Palette to update.
   --  @param Query New query text.
   procedure Set_Query (P : in out Palette; Query : String);

   --  Reset the query, selection and scroll (e.g. when closing the palette).
   --
   --  @param P Palette to reset.
   procedure Reset (P : in out Palette);

   --  Move the highlighted result by Delta_Rows, clamped (or wrapped when
   --  Wrap_Selection is set) to the result range.
   --
   --  @param P Palette to update.
   --  @param Delta_Rows Rows to move; negative moves up.
   procedure Move_Selection (P : in out Palette; Delta_Rows : Integer);

   --  Highlight the first result (or clear when there are none).
   --
   --  @param P Palette to update.
   procedure Select_First (P : in out Palette);

   --  Highlight the last result (or clear when there are none).
   --
   --  @param P Palette to update.
   procedure Select_Last (P : in out Palette);

   --  Move by a page (the last-rendered visible row count), clamped.
   --
   --  @param P Palette to update.
   --  @param Down True to move down, False to move up.
   procedure Page (P : in out Palette; Down : Boolean);

   --  Offer the scrollbar a press: on its thumb it takes hold of it for
   --  Drag_Scrollbar, beside the thumb it turns a page.  The selection
   --  stays among the results in view.
   --
   --  @param P The palette.
   --  @param X Pointer X in pixels.
   --  @param Y Pointer Y in pixels.
   --  @param Taken Whether the press was on the bar, and is nothing else's.
   procedure Press_Scrollbar (P : in out Palette; X, Y : Integer; Taken : out Boolean);

   --  Have the thumb held since such a press follow the pointer.
   --
   --  @param P The palette.
   --  @param Y Pointer Y in pixels.
   procedure Drag_Scrollbar (P : in out Palette; Y : Integer);

   --  Select the result at a window coordinate, using the most recent layout.
   --  A query or command-list change since then drops that layout (it maps to
   --  the old results), so a click before the next Build_Frame hits nothing.
   --
   --  @param P Palette to update.
   --  @param X Horizontal window coordinate in pixels.
   --  @param Y Vertical window coordinate in pixels.
   --  @return True when a result row was hit (and is now selected).
   function Click (P : in out Palette; X : Integer; Y : Integer) return Boolean;

   --  The current query text.
   --
   --  @param P Palette to inspect.
   --  @return The query.
   function Query (P : Palette) return String;

   --  The query as a text field: its text, its caret and what is selected.
   --
   --  @param P Palette to inspect.
   --  @return The field.
   function Query_Field (P : Palette) return Guikit.Text_Fields.Field_State;

   --  Put the query's caret at Cursor and select what is between it and
   --  Anchor, nothing when they are the same.
   --
   --  @param P Palette to update.
   --  @param Cursor Byte offset into the query, clamped to a character's start.
   --  @param Anchor Where the selection began, likewise.
   procedure Select_Query (P : in out Palette; Cursor : Natural; Anchor : Natural);

   --  Where the last frame drew the query, for a press or a drag in it.
   --
   --  @param P Palette to inspect.
   --  @return The field, of no width before the first frame.
   function Drawn_Query (P : Palette) return Guikit.Text_Fields.Drawn_Field;

   --  One-based index of the highlighted result (0 when none).
   --
   --  @param P Palette to inspect.
   --  @return The highlighted result's index, or 0.
   function Selected_Index (P : Palette) return Natural;

   --  Number of results matching the current query.
   --
   --  @param P Palette to inspect.
   --  @return The result count.
   function Result_Count (P : Palette) return Natural;

   --  The Id of the highlighted command, or 0 when nothing is selected.
   --
   --  @param P Palette to inspect.
   --  @return The highlighted command's Id, or 0.
   function Selected_Id (P : Palette) return Natural;

   --  The current query's matching commands, ranked best-first (for a caller
   --  that maintains its own snapshot/tests of the result set).
   --
   --  @param P Palette to inspect.
   --  @return The matching commands, best first.
   function Results (P : Palette) return Command_Vectors.Vector;

   --  Render the palette within a region and remember the row layout for Click.
   --
   --  Emits the panel (with drop shadow + close button when Overlay), the search
   --  box + query/placeholder + caret, the result rows (with optional icons and
   --  shortcuts), the empty-state message and the scrollbar, plus one
   --  accessibility node per element: a list node (Set_Results_Name) over the
   --  results area holds the visible rows' list-item nodes. The caller submits
   --  Rectangles/Text/Icons and owns the accessibility nodes.
   --
   --  @param P Palette to render (updates its cached row layout + scroll offset).
   --  @param Region_X Left edge of the palette region in pixels.
   --  @param Region_Y Top edge of the palette region in pixels.
   --  @param Region_Width Palette region width in pixels.
   --  @param Region_Height Palette region height in pixels.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Focused Whether the search box has keyboard focus (caret/ring).
   --  @param Hover_X Cursor X in pixels (negative when off-window).
   --  @param Hover_Y Cursor Y in pixels.
   --  @param Rectangles Out: rectangle commands; whatever the vectors held
   --  before is dropped, here and in the parameters below.
   --  @param Text Out: text commands.
   --  @param Icons Out: icon commands.
   --  @param Accessibility Out: accessibility nodes for the palette elements.
   --  @param Has_Glyph Whether the fonts the text is drawn with draw a code
   --  point, so a field's caret stands where the drawn text has it
   --  (Guikit.Text_Fields); null asks Guikit.Bidi.Can_Draw_Form, which
   --  answers for the fonts Guikit.Text draws with.
   procedure Build_Frame
     (P             : in out Palette;
      Region_X      : Natural;
      Region_Y      : Natural;
      Region_Width  : Natural;
      Region_Height : Natural;
      Clip_Width    : Natural;
      Clip_Height   : Natural;
      Focused       : Boolean;
      Hover_X       : Integer;
      Hover_Y       : Integer;
      Rectangles    : out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text          : out Guikit.Draw.Text_Command_Vectors.Vector;
      Icons         : out Guikit.Draw.Icon_Command_Vectors.Vector;
      Accessibility : out Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Has_Glyph     : access function (Codepoint : Natural) return Boolean := null);

private

   --  Cached geometry of one rendered result row, for click hit-testing.
   --
   --  @field Result_Index One-based rank in the filtered command list.
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field W Hit width in pixels.
   --  @field H Hit height in pixels.
   type Row_Rect is record
      Result_Index : Positive := 1;
      X, Y, W, H   : Natural := 0;
   end record;

   --  Hit boxes for the results drawn in the last frame.
   package Row_Rect_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Row_Rect);

   --  Counts Set_Commands calls, so the cached results know which command
   --  list they were ranked from (wraps; only equality matters).
   type Revision_Number is mod 2 ** 32;

   --  Cached search inputs, ranked commands and viewport state.
   --
   --  @field Config Presentation and navigation policy.
   --  @field Fold Optional case-folding callback.
   --  @field Commands Complete search corpus.
   --  @field Field Current search text, its caret and what is selected in it.
   --  @field Drawn Where the last frame drew the search text.
   --  @field Ranked_Query Query used to populate Ranked.
   --  @field Ranked_Revision Command revision used to populate Ranked.
   --  @field Offset Number of ranked entries above the viewport.
   --  @field Bar The results' scrollbar as last drawn.
   type Palette is record
      Config       : Configuration;
      Results_Name : UString;   --  the result list's accessible name
      Fold         : Guikit.Palette.Fold_Function := null;
      Commands     : Command_Vectors.Vector;
      Revision     : Revision_Number := 0;   --  bumped by every Set_Commands
      Field        : Guikit.Text_Fields.Field_State;
      Drawn        : Guikit.Text_Fields.Drawn_Field;
      --  The ranked results for (Ranked_Query, Ranked_Revision). Every query or
      --  command-list edit refreshes them, so the queries read them as they are
      --  instead of re-running the search (and its allocations) on every call.
      Ranked          : Command_Vectors.Vector;
      Ranked_Query    : UString;
      Ranked_Revision : Revision_Number := 0;
      Selected     : Natural := 0;   --  1-based into the results, 0 = none
      Offset       : Natural := 0;
      Bar          : Guikit.Scroll_Bars.Bar;
      Rows         : Row_Rect_Vectors.Vector;  --  from the last Build_Frame
      Visible_Rows : Natural := 0;             --  from the last Build_Frame
   end record;

end Guikit.Command_Palette;
