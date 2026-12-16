--  The pointer's shape over a GLFW window, from the system's standard
--  cursors (the arrow, the text beam, the hand, the resize arrows).
package Glfw.Windows.Cursor_Shape is

   --  A standard pointer shape.
   type Shape is
     (Arrow,               --  the default pointer
      Text_Beam,           --  over editable text
      Hand,                --  over a link
      Horizontal_Resize,   --  over an edge dragged left and right
      Vertical_Resize);    --  over an edge dragged up and down

   --  Show Shape while the pointer is over Window. Each standard cursor is
   --  made once and kept; a shape the system lacks leaves the arrow.
   --
   --  @param Window GLFW window whose pointer changes.
   --  @param To The shape to show.
   procedure Set
     (Window : not null access Glfw.Windows.Window;
      To     : Shape);

end Glfw.Windows.Cursor_Shape;
