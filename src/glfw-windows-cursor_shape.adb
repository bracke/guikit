with Interfaces.C;
with System;

package body Glfw.Windows.Cursor_Shape is

   function Raw_Create_Standard_Cursor (Kind : Interfaces.C.int) return System.Address
   with Import, Convention => C, External_Name => "glfwCreateStandardCursor";

   procedure Raw_Set_Cursor (Window : System.Address; Cursor : System.Address)
   with Import, Convention => C, External_Name => "glfwSetCursor";

   --  GLFW's standard cursor ids (glfw3.h).
   Ids : constant array (Shape) of Interfaces.C.int :=
     [Arrow             => 16#00036001#,
      Text_Beam         => 16#00036002#,
      Hand              => 16#00036004#,
      Horizontal_Resize => 16#00036005#,
      Vertical_Resize   => 16#00036006#];

   --  The cursors made so far; Null_Address until first asked for. GLFW
   --  calls run on the main thread, so no lock guards these.
   Made  : array (Shape) of System.Address := [others => System.Null_Address];
   Tried : array (Shape) of Boolean := [others => False];

   procedure Set
     (Window : not null access Glfw.Windows.Window;
      To     : Shape)
   is
   begin
      if To = Arrow then
         --  A null cursor is the window's default arrow.
         Raw_Set_Cursor (Window.Handle, System.Null_Address);
         return;
      end if;
      if not Tried (To) then
         Tried (To) := True;
         Made (To) := Raw_Create_Standard_Cursor (Ids (To));
      end if;
      Raw_Set_Cursor (Window.Handle, Made (To));
   end Set;

end Glfw.Windows.Cursor_Shape;
