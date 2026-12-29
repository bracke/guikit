--  Domain-free keyboard and pointer input primitives.
--
--  These generic input value types (key codes, modifier keys, and directional
--  navigation) describe raw user input independently of any file-manager
--  domain concept. They live under Guikit so the presentation and input
--  layer stays free of dependencies on the model, settings, commands, and
--  other domain packages; the compiler enforces that boundary.
package Guikit.Input is

   --  A discrete movement direction produced by directional keys, used to
   --  drive selection, caret, and settings-field navigation.
   --
   --  @enum Move_Left Step toward the left.
   --  @enum Move_Right Step toward the right.
   --  @enum Move_Up Step to the preceding row.
   --  @enum Move_Down Step to the following row.
   type Navigation_Direction is
     (Move_Left,
      Move_Right,
      Move_Up,
      Move_Down);

   --  A keyboard modifier key. Modifier state is tracked per key rather than
   --  as an opaque mask so platform bindings can map each key independently.
   --
   --  @enum Shift_Key Shift modifier.
   --  @enum Control_Key Control modifier.
   --  @enum Alt_Key Alternate modifier.
   --  @enum Meta_Key System or command modifier.
   type Modifier_Key is
     (Shift_Key,
      Control_Key,
      Alt_Key,
      Meta_Key);

   --  The set of modifier keys held down for an input event.
   type Modifier_Set is array (Modifier_Key) of Boolean;

   --  The empty modifier set: no modifier keys held.
   No_Modifiers : constant Modifier_Set := [others => False];

   --  A logical keyboard key, abstracted from platform-specific scan codes.
   --
   --  @enum Key_Unknown Key outside the toolkit mapping.
   --  @enum Key_0 0 key.
   --  @enum Key_1 1 key.
   --  @enum Key_2 2 key.
   --  @enum Key_3 3 key.
   --  @enum Key_4 4 key.
   --  @enum Key_A A key.
   --  @enum Key_B B key.
   --  @enum Key_C C key.
   --  @enum Key_D D key.
   --  @enum Key_F F key.
   --  @enum Key_I I key.
   --  @enum Key_L L key.
   --  @enum Key_N N key.
   --  @enum Key_P P key.
   --  @enum Key_R R key.
   --  @enum Key_S S key.
   --  @enum Key_V V key.
   --  @enum Key_X X key.
   --  @enum Key_Z Z key.
   --  @enum Key_Comma Comma key.
   --  @enum Key_Equal Positive zoom key family, including keypad plus.
   --  @enum Key_Minus Negative zoom key family, including keypad minus.
   --  @enum Key_Backspace Backspace key.
   --  @enum Key_Delete Delete key.
   --  @enum Key_F2 F2 key.
   --  @enum Key_F5 F5 key.
   --  @enum Key_Escape Escape key.
   --  @enum Key_Return Enter or keypad Enter.
   --  @enum Key_Left Left key.
   --  @enum Key_Right Right key.
   --  @enum Key_Up Up key.
   --  @enum Key_Down Down key.
   --  @enum Key_Home Home key.
   --  @enum Key_End End key.
   --  @enum Key_Page_Up Page Up key.
   --  @enum Key_Page_Down Page Down key.
   --  @enum Key_Space Space key.
   --  @enum Key_5 5 key.
   --  @enum Key_6 6 key.
   --  @enum Key_7 7 key.
   --  @enum Key_8 8 key.
   --  @enum Key_9 9 key.
   --  @enum Key_E E key.
   --  @enum Key_G G key.
   --  @enum Key_H H key.
   --  @enum Key_J J key.
   --  @enum Key_K K key.
   --  @enum Key_M M key.
   --  @enum Key_O O key.
   --  @enum Key_Q Q key.
   --  @enum Key_T T key.
   --  @enum Key_U U key.
   --  @enum Key_W W key.
   --  @enum Key_Y Y key.
   --  @enum Key_F1 F1 key.
   --  @enum Key_F3 F3 key.
   --  @enum Key_F4 F4 key.
   --  @enum Key_F6 F6 key.
   --  @enum Key_F7 F7 key.
   --  @enum Key_F8 F8 key.
   --  @enum Key_F9 F9 key.
   --  @enum Key_F10 F10 key.
   --  @enum Key_F11 F11 key.
   --  @enum Key_F12 F12 key.
   --  @enum Key_Tab Tab key.
   --  @enum Key_Insert Insert key.
   type Key_Code is
     (Key_Unknown,
      Key_0,
      Key_1,
      Key_2,
      Key_3,
      Key_4,
      Key_A,
      Key_B,
      Key_C,
      Key_D,
      Key_F,
      Key_I,
      Key_L,
      Key_N,
      Key_P,
      Key_R,
      Key_S,
      Key_V,
      Key_X,
      Key_Z,
      Key_Comma,
      Key_Equal,
      Key_Minus,
      Key_Backspace,
      Key_Delete,
      Key_F2,
      Key_F5,
      Key_Escape,
      Key_Return,
      Key_Left,
      Key_Right,
      Key_Up,
      Key_Down,
      Key_Home,
      Key_End,
      Key_Page_Up,
      Key_Page_Down,
      Key_Space,
      Key_5, Key_6, Key_7, Key_8, Key_9,
      Key_E, Key_G, Key_H, Key_J, Key_K, Key_M, Key_O, Key_Q, Key_T, Key_U, Key_W, Key_Y,
      Key_F1, Key_F3, Key_F4, Key_F6, Key_F7, Key_F8, Key_F9, Key_F10, Key_F11, Key_F12,
      Key_Tab, Key_Insert,
      Key_Menu);  --  the Menu (Application) key that opens a context menu

   --  The move along a list or grid a navigation key asks for: a step in a
   --  direction (an arrow), the first or the last row (Home, End), or a page
   --  (Page Up, Page Down). One mapping for every list the keys move through,
   --  in every application: a file grid, a menu, a command palette.
   --
   --  @enum No_Grid_Move Leave selection unchanged.
   --  @enum Grid_Step Move in the specified direction.
   --  @enum Grid_First Select the first item.
   --  @enum Grid_Last Select the last item.
   --  @enum Grid_Page_Up Move back one page.
   --  @enum Grid_Page_Down Move forward one page.
   type Grid_Move is (No_Grid_Move, Grid_Step, Grid_First, Grid_Last, Grid_Page_Up, Grid_Page_Down);

   --  Grid movement requested by a keyboard event.
   --
   --  @field Move Operation to apply to the current selection.
   type Grid_Navigation is record
      Move      : Grid_Move := No_Grid_Move;
      --  The step's direction; meaningful for Grid_Step only.
      Direction : Navigation_Direction := Move_Down;
   end record;

   --  The grid move Key names, ignoring modifiers.
   --
   --  @param Key Key pressed.
   --  @return Its move, or No_Grid_Move for a key that is no navigation key.
   function Grid_Navigation_Of (Key : Key_Code) return Grid_Navigation is
     (case Key is
         when Key_Left      => (Grid_Step, Move_Left),
         when Key_Right     => (Grid_Step, Move_Right),
         when Key_Up        => (Grid_Step, Move_Up),
         when Key_Down      => (Grid_Step, Move_Down),
         when Key_Home      => (Move => Grid_First, others => <>),
         when Key_End       => (Move => Grid_Last, others => <>),
         when Key_Page_Up   => (Move => Grid_Page_Up, others => <>),
         when Key_Page_Down => (Move => Grid_Page_Down, others => <>),
         when others        => (others => <>));

   --  How far a list's highlight moves for a navigation key, in rows: one up
   --  or down (and left or right too, for a list laid out Across, a row of
   --  swatches or a palette's grid), Home and End past the first and the last
   --  of Rows (the highlight clamps there), the page keys and anything else
   --  not at all -- a list that pages measures its own page.
   --
   --  @param Navigation The key's move (Grid_Navigation_Of).
   --  @param Rows How many rows the list has.
   --  @param Across Whether Left and Right step too.
   --  @return The signed step, 0 for none.
   function List_Step
     (Navigation : Grid_Navigation;
      Rows       : Natural;
      Across     : Boolean := False)
      return Integer is
     (case Navigation.Move is
         when Grid_Step =>
           (case Navigation.Direction is
               when Move_Up    => -1,
               when Move_Down  => 1,
               when Move_Left  => (if Across then -1 else 0),
               when Move_Right => (if Across then 1 else 0)),
         when Grid_First => -Rows,
         when Grid_Last  => Rows,
         when others     => 0);

   --  Whether Control is the one modifier held: the word-wise editing keys
   --  (Ctrl+Backspace, Ctrl+Left) take Control alone.
   --
   --  @param Modifiers The modifiers held.
   --  @return True for Control and nothing else.
   function Control_Only (Modifiers : Modifier_Set) return Boolean is
     (Modifiers = Modifier_Set'[Control_Key => True, others => False]);

end Guikit.Input;
