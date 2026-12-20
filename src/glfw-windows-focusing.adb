with System;

package body Glfw.Windows.Focusing is

   procedure Raw_Focus (Window : System.Address)
   with Import, Convention => C, External_Name => "glfwFocusWindow";

   procedure Raw_Request_Attention (Window : System.Address)
   with Import, Convention => C, External_Name => "glfwRequestWindowAttention";

   procedure Request (Window : not null access Glfw.Windows.Window) is
   begin
      Raw_Focus (Window.Handle);
      Raw_Request_Attention (Window.Handle);
   end Request;

end Glfw.Windows.Focusing;
