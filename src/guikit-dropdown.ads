with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

with Guikit.Draw;
with Guikit.Input;
with Guikit.Scroll_Bars;

package Guikit.Dropdown is
   --  A dropdown: a box showing the chosen option and an arrow, which opens a
   --  scrolling list of all of them. For a choice among more options than fit
   --  side by side (Guikit.Segmented shows those).
   --
   --  The box is drawn by Draw_Box wherever the caller has it. The open list is
   --  a List_State, one for each box that can be open: it holds the highlight and
   --  the scroll and remembers where Draw_List put it, for Click. The caller
   --  keeps the options and which of them is chosen, draws the list last, so it
   --  lies over the rest, and offers the open list its keys, typed text, wheel
   --  and clicks first. An Outcome of Chosen means that the highlighted option
   --  was picked and the list is closed.

   --  Variable-length UTF-8 text retained by the control.
   subtype UString is Ada.Strings.Unbounded.Unbounded_String;

   --  Option captions in list order.
   package Label_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => UString,
      "="          => Ada.Strings.Unbounded."=");

   --  What an input did to the open list.
   type Outcome is
     (Ignored,     --  not the list's: the caller may act on it
      Updated,     --  the highlight or the scroll may have moved; still open
      Chosen,      --  the option Highlighted names was picked; closed
      Dismissed);  --  closed without a choice

   --  Open state, highlight, scroll offset and last drawn geometry for one dropdown.
   type List_State is private;

   --  Open the list, the chosen option highlighted and in view.
   --
   --  @param List List to open.
   --  @param Count How many options there are; with none it stays closed.
   --  @param Current The chosen option, 1-based; 0 when none is.
   procedure Open (List : in out List_State; Count : Natural; Current : Natural);

   --  Close the list without a choice.
   --
   --  @param List List to close.
   procedure Close (List : in out List_State);

   --  Check whether the dropdown is displaying its options.
   --
   --  @param List List to query.
   --  @return True while the list is open.
   function Is_Open (List : List_State) return Boolean;

   --  Identify the option that a confirmation would select.
   --
   --  @param List List to query.
   --  @return The highlighted option, 1-based, also just after it was chosen;
   --    0 when the list was never open.
   function Highlighted (List : List_State) return Natural;

   --  Count the options hidden above the list viewport.
   --
   --  @param List List to query.
   --  @return How many options are scrolled off above the open list's first.
   function Scroll_Offset (List : List_State) return Natural;

   --  Whether a key opens the list of a closed box that has the keyboard:
   --  Enter, Space or Alt+Down.
   --
   --  @param Key The key pressed.
   --  @param Modifiers The modifiers held.
   --  @return True when it does.
   function Opens (Key : Guikit.Input.Key_Code; Modifiers : Guikit.Input.Modifier_Set) return Boolean;

   --  A key for the open list: Up, Down, Page Up, Page Down, Home and End move
   --  the highlight, stopping at the ends; Enter and Space choose it; Escape,
   --  Alt+Up and Alt+Down close the list, and so do Tab and Shift+Tab. Left
   --  and Right do nothing.
   --
   --  @param List List the key is for; closed, it ignores every key.
   --  @param Key The key pressed.
   --  @param Modifiers The modifiers held.
   --  @return What the key did.
   function Handle_Key
     (List      : in out List_State;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set) return Outcome;

   --  Typed text for the open list: highlight the next option after the
   --  highlighted one that begins with it, whatever its case or accents,
   --  going round at the end. The same letter again goes on to the next.
   --
   --  @param List List the text is for; closed, nothing changes.
   --  @param Labels The options as shown.
   --  @param Text What was typed, UTF-8.
   procedure Type_Text (List : in out List_State; Labels : Label_Vectors.Vector; Text : String);

   --  Scroll the open list; the highlight stays on its option.
   --
   --  @param List List to scroll; closed, nothing changes.
   --  @param Rows Options to scroll by (positive scrolls down).
   procedure Scroll (List : in out List_State; Rows : Integer);

   --  Offer the scrollbar a press: on its thumb it takes hold of it for
   --  Drag_Scrollbar, beside the thumb it turns a page.
   --
   --  @param List The list.
   --  @param X Pointer X in pixels.
   --  @param Y Pointer Y in pixels.
   --  @param Taken Whether the press was on the bar, and is nothing else's.
   procedure Press_Scrollbar (List : in out List_State; X, Y : Integer; Taken : out Boolean);

   --  Have the thumb held since such a press follow the pointer.
   --
   --  @param List The list.
   --  @param Y Pointer Y in pixels.
   procedure Drag_Scrollbar (List : in out List_State; Y : Integer);

   --  A press anywhere in the window while the list is open, tested against
   --  where Draw_List last put it: on an option it chooses that one, on the
   --  scrollbar beside the thumb it turns a page, elsewhere it closes the
   --  list. The caller does nothing more with a press the list took.
   --
   --  @param List List to test.
   --  @param X Pointer X in pixels.
   --  @param Y Pointer Y in pixels.
   --  @return What the press did; Ignored only when the list is closed.
   function Click (List : in out List_State; X : Integer; Y : Integer) return Outcome;

   --  The width a box needs to show each label whole, its arrow included.
   --
   --  @param Labels The options as shown.
   --  @param Line_Height Height of one line of text in pixels.
   --  @return The width in pixels.
   function Natural_Width (Labels : Label_Vectors.Vector; Line_Height : Positive) return Natural;

   --  Draw the closed box: a field with the chosen option and an arrow. A
   --  label too long for it ends in an ellipsis.
   --
   --  @param Rectangles Rectangle commands to append to.
   --  @param Text Text commands to append to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Box left edge in pixels.
   --  @param Y Box top edge in pixels.
   --  @param Width Box width in pixels.
   --  @param Height Box height in pixels.
   --  @param Line_Height Height of one line of text in pixels.
   --  @param Label The chosen option as shown.
   --  @param Open Whether its list is open, which the border shows.
   --  @param Enabled False draws it muted.
   procedure Draw_Box
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text        : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive;
      Label       : UString;
      Open        : Boolean;
      Enabled     : Boolean := True);

   --  Draw the open list over what the vectors hold, and remember where, for
   --  Click. It hangs below its box, or stands above it where there is more
   --  room and too little below; it never leaves the given region, is at
   --  least as wide as the box, and scrolls when not all options fit. Text
   --  already queued under it is dropped, since text is drawn above every
   --  rectangle. An option the pointer moves onto is highlighted; a resting
   --  pointer leaves the highlight to the keys. Draws nothing when closed.
   --
   --  @param List List to draw.
   --  @param Labels The options as shown.
   --  @param Current The chosen option, which is marked; 0 when none is.
   --  @param Rectangles Rectangle commands to append to.
   --  @param Text Text commands to append to.
   --  @param Accessibility Accessibility nodes to append to: the list and
   --    each option in view, the highlighted one focused.
   --  @param Name What the list is of, for the screen reader.
   --  @param Box_X Left edge of the list's box in pixels.
   --  @param Box_Y Top edge of the box in pixels.
   --  @param Box_Width Width of the box in pixels.
   --  @param Box_Height Height of the box in pixels.
   --  @param Region_X Left edge of the region the list stays in, in pixels.
   --  @param Region_Y Top edge of the region in pixels.
   --  @param Region_Width Width of the region in pixels.
   --  @param Region_Height Height of the region in pixels.
   --  @param Line_Height Height of one line of text in pixels.
   --  @param Hover_X Pointer X in pixels (negative when off-window).
   --  @param Hover_Y Pointer Y in pixels.
   procedure Draw_List
     (List          : in out List_State;
      Labels        : Label_Vectors.Vector;
      Current       : Natural;
      Rectangles    : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text          : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Accessibility : in out Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Name          : UString;
      Box_X         : Natural;
      Box_Y         : Natural;
      Box_Width     : Natural;
      Box_Height    : Natural;
      Region_X      : Natural;
      Region_Y      : Natural;
      Region_Width  : Natural;
      Region_Height : Natural;
      Line_Height   : Positive;
      Hover_X       : Integer;
      Hover_Y       : Integer);

private

   --  Interaction and geometry retained between dropdown frames.
   --
   --  @field Opened Whether the popup is active.
   --  @field Count Total options available.
   --  @field Highlight One-based highlighted option or zero.
   --  @field Seen_X Last observed horizontal pointer coordinate.
   --  @field Seen_Y Last observed vertical pointer coordinate.
   --  @field Row_H Height of an option in pixels.
   --  @field Bar_W Scrollbar width in pixels.
   --  @field Bar The scrollbar as last drawn.
   type List_State is record
      Opened    : Boolean := False;
      Count     : Natural := 0;
      Highlight : Natural := 0;
      First     : Natural := 0;   --  options scrolled off above the view
      Rows      : Positive := 1;  --  options in view, from the last draw
      --  The highlight moved by a key: the next draw scrolls it into view.
      Reveal    : Boolean := False;
      --  The pointer at the last draw, once there was one since opening.
      Seen      : Boolean := False;
      Seen_X    : Integer := -1;
      Seen_Y    : Integer := -1;
      --  Where the last draw put the options, the scrollbar (0 wide when
      --  all are in view) and its thumb.
      X, Y, W   : Natural := 0;
      Row_H     : Positive := 1;
      Bar_W     : Natural := 0;
      Bar       : Guikit.Scroll_Bars.Bar;
   end record;

   --  Check whether the dropdown is displaying its options.
   --
   --  @param List Dropdown state to inspect.
   --  @return True while options are visible.
   function Is_Open (List : List_State) return Boolean is (List.Opened);

   --  Identify the option that a confirmation would select.
   --
   --  @param List Dropdown state to inspect.
   --  @return One-based highlight index or zero for no highlight.
   function Highlighted (List : List_State) return Natural is (List.Highlight);

   --  Count the options hidden above the list viewport.
   --
   --  @param List Dropdown state to inspect.
   --  @return Number of options above the visible area.
   function Scroll_Offset (List : List_State) return Natural is (List.First);

end Guikit.Dropdown;
