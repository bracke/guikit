with Interfaces.C;
with System;

package body Glfw.Windows.Full_Screen is

   use type System.Address;
   use type Interfaces.C.int;
   subtype C_Int is Interfaces.C.int;

   type C_Int_Access is access all C_Int with Convention => C;

   type Raw_Video_Mode is record
      Width, Height, Red_Bits, Green_Bits, Blue_Bits, Refresh_Rate : C_Int;
   end record
   with Convention => C;
   type Raw_Video_Mode_Access is access constant Raw_Video_Mode with Convention => C;

   type Address_Array is array (Natural range 0 .. 255) of System.Address with Convention => C;
   type Address_Array_Access is access constant Address_Array with Convention => C;

   function Raw_Window_Monitor (Window : System.Address) return System.Address
   with Import, Convention => C, External_Name => "glfwGetWindowMonitor";

   procedure Raw_Set_Window_Monitor
     (Window  : System.Address;
      Monitor : System.Address;
      X, Y    : C_Int;
      Width   : C_Int;
      Height  : C_Int;
      Refresh : C_Int)
   with Import, Convention => C, External_Name => "glfwSetWindowMonitor";

   procedure Raw_Window_Pos (Window : System.Address; X, Y : C_Int_Access)
   with Import, Convention => C, External_Name => "glfwGetWindowPos";

   procedure Raw_Window_Size (Window : System.Address; Width, Height : C_Int_Access)
   with Import, Convention => C, External_Name => "glfwGetWindowSize";

   function Raw_Primary_Monitor return System.Address
   with Import, Convention => C, External_Name => "glfwGetPrimaryMonitor";

   function Raw_Monitors (Count : C_Int_Access) return Address_Array_Access
   with Import, Convention => C, External_Name => "glfwGetMonitors";

   procedure Raw_Monitor_Pos (Monitor : System.Address; X, Y : C_Int_Access)
   with Import, Convention => C, External_Name => "glfwGetMonitorPos";

   function Raw_Video_Mode_Of (Monitor : System.Address) return Raw_Video_Mode_Access
   with Import, Convention => C, External_Name => "glfwGetVideoMode";

   --  GLFW's "don't care" for the refresh rate: the monitor's own.
   Dont_Care : constant C_Int := -1;

   function Is_Full_Screen (Window : not null access Glfw.Windows.Window) return Boolean is
     (Window.Handle /= System.Null_Address and then Raw_Window_Monitor (Window.Handle) /= System.Null_Address);

   procedure Enter (Window : not null access Glfw.Windows.Window; Saved : out Windowed_Place) is
      X, Y, W, H : aliased C_Int := 0;
      Count      : aliased C_Int := 0;
      Chosen     : System.Address := System.Null_Address;
   begin
      Saved := (others => <>);
      if Window.Handle = System.Null_Address or else Is_Full_Screen (Window) then
         return;
      end if;
      Raw_Window_Pos (Window.Handle, X'Unchecked_Access, Y'Unchecked_Access);
      Raw_Window_Size (Window.Handle, W'Unchecked_Access, H'Unchecked_Access);
      Saved := (X => Integer (X), Y => Integer (Y), Width => Natural'Max (0, Integer (W)),
                Height => Natural'Max (0, Integer (H)));
      --  The monitor holding the window's middle.
      declare
         Middle_X : constant Integer := Saved.X + Saved.Width / 2;
         Middle_Y : constant Integer := Saved.Y + Saved.Height / 2;
         List     : constant Address_Array_Access := Raw_Monitors (Count'Unchecked_Access);
      begin
         if List /= null then
            for Index in 0 .. Integer'Min (Integer (Count), Address_Array'Length) - 1 loop
               declare
                  MX, MY : aliased C_Int := 0;
                  Mode   : constant Raw_Video_Mode_Access := Raw_Video_Mode_Of (List (Index));
               begin
                  Raw_Monitor_Pos (List (Index), MX'Unchecked_Access, MY'Unchecked_Access);
                  if Mode /= null
                    and then Middle_X >= Integer (MX) and then Middle_X < Integer (MX) + Integer (Mode.Width)
                    and then Middle_Y >= Integer (MY) and then Middle_Y < Integer (MY) + Integer (Mode.Height)
                  then
                     Chosen := List (Index);
                     exit;
                  end if;
               end;
            end loop;
         end if;
      end;
      if Chosen = System.Null_Address then
         Chosen := Raw_Primary_Monitor;
      end if;
      if Chosen = System.Null_Address then
         return;
      end if;
      declare
         Mode : constant Raw_Video_Mode_Access := Raw_Video_Mode_Of (Chosen);
      begin
         if Mode /= null then
            Raw_Set_Window_Monitor (Window.Handle, Chosen, 0, 0, Mode.Width, Mode.Height, Dont_Care);
         end if;
      end;
   end Enter;

   procedure Leave (Window : not null access Glfw.Windows.Window; Saved : Windowed_Place) is
   begin
      if Window.Handle = System.Null_Address or else not Is_Full_Screen (Window) then
         return;
      end if;
      Raw_Set_Window_Monitor
        (Window.Handle, System.Null_Address, C_Int (Saved.X), C_Int (Saved.Y),
         C_Int (Natural'Max (Saved.Width, 320)), C_Int (Natural'Max (Saved.Height, 240)), Dont_Care);
   end Leave;

end Glfw.Windows.Full_Screen;
