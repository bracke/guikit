separate (Guikit.Vulkan)
function Initialize
  (Renderer : in out Vulkan_Renderer; Headless : Boolean)
   return Vulkan_Status
is
   Surface_Name : aliased Interfaces.C.char_array := Interfaces.C.To_C ("VK_KHR_surface");
   Headless_Name : aliased Interfaces.C.char_array := Interfaces.C.To_C ("VK_EXT_headless_surface");
   Offscreen : aliased Address_Array (1 .. 2) :=
     [Surface_Name (0)'Address, Headless_Name (0)'Address];
   Extension_Count : Interfaces.Unsigned_32 := (if Headless then 2 else 0);
   Extension_Names : constant System.Address :=
     (if Headless then Offscreen'Address else Glfw.Windows.Vulkan.Required_Instance_Extensions (Extension_Count));

   Instance_Handle : aliased Vk.Instance_T := System.Null_Address;
   Instance_Result : Vk.Result_T;

   Max_Devices  : constant := 16;
   type Device_Array is array (1 .. Max_Devices) of aliased Vk.Physical_Device_T
     with Convention => C;
   Device_Count : aliased Interfaces.Unsigned_32 := Max_Devices;
   Devices      : aliased Device_Array := [others => System.Null_Address];
   Physical     : Vk.Physical_Device_T := System.Null_Address;
   Device_Result : Vk.Result_T;

   --  Whether Device has a queue family that draws.
   function Draws (Device : Vk.Physical_Device_T) return Boolean is
      Count      : aliased Interfaces.Unsigned_32 := 0;
      Properties : Queue_Family_Array (1 .. 32);
   begin
      Vk.Get_Physical_Device_Queue_Family_Properties
        (physical_Device               => Device,
         p_Queue_Family_Property_Count => Count'Address,
         p_Queue_Family_Properties     => System.Null_Address);
      if Count > Properties'Length then
         Count := Properties'Length;
      end if;
      if Count = 0 then
         return False;
      end if;
      Vk.Get_Physical_Device_Queue_Family_Properties
        (physical_Device               => Device,
         p_Queue_Family_Property_Count => Count'Address,
         p_Queue_Family_Properties     => Properties (Properties'First)'Address);
      return (for some Index in 1 .. Natural (Count) =>
                (Properties (Index).queue_Flags and Vk.QUEUE_GRAPHICS_BIT) /= 0
                and then Properties (Index).queue_Count > 0);
   end Draws;

   --  The device's name, as Vulkan reports it.
   function Name_Of (Properties : Vk.Physical_Device_Properties_T) return String is
      Text : String (1 .. Properties.device_Name'Length);
      Last : Natural := 0;
   begin
      for Char of Properties.device_Name loop
         exit when Interfaces.C.To_Ada (Char) = ASCII.NUL;
         Last := Last + 1;
         Text (Last) := Interfaces.C.To_Ada (Char);
      end loop;
      return Text (1 .. Last);
   end Name_Of;
begin
   Shutdown (Renderer);

   if Extension_Count = 0 or else Extension_Names = System.Null_Address then
      Renderer.Last_Status := Vulkan_Surface_Unsupported;
      return Renderer.Last_Status;
   end if;

   declare
      Required : constant Address_Array (1 .. Natural (Extension_Count))
        with Import, Address => Extension_Names;
      Portable : constant Boolean := Offers_Extension (System.Null_Address, Portability_Enumeration);
      Portability_Name : aliased Interfaces.C.char_array := Interfaces.C.To_C (Portability_Enumeration);
      Names : aliased Address_Array (1 .. Required'Length + 1) :=
        [for I in 1 .. Required'Length + 1 =>
           (if I <= Required'Length then Required (I)
            else Portability_Name (Portability_Name'First)'Address)];
      --  Vulkan 1.1, for what the pipeline relies on: its viewport has a
      --  negative height, to turn Y down as the frame's pixels go, which
      --  1.0 allows only with VK_KHR_maintenance1. Asked for without it,
      --  a real GPU's driver may draw nothing at all (an AMD Radeon 780M
      --  on Windows showed an empty window); software renderers draw anyway.
      Application_Info : aliased Vk.Application_Info_T :=
        (s_Type              => Vk.STRUCTURE_TYPE_APPLICATION_INFO,
         p_Next              => System.Null_Address,
         p_Application_Name  => System.Null_Address,
         application_Version => 0,
         p_Engine_Name       => System.Null_Address,
         engine_Version      => 0,
         api_Version         => Api_Version_1_1);
      Instance_Info : aliased Vk.Instance_Create_Info_T :=
        (s_Type                   => Vk.STRUCTURE_TYPE_INSTANCE_CREATE_INFO,
         p_Next                   => System.Null_Address,
         flags                    => (if Portable then Create_Enumerate_Portability else 0),
         p_Application_Info       => Application_Info'Address,
         enabled_Layer_Count      => 0,
         pp_Enabled_Layer_Names   => System.Null_Address,
         enabled_Extension_Count  => Extension_Count + (if Portable then 1 else 0),
         pp_Enabled_Extension_Names => Names'Address);
   begin
      Instance_Result :=
        Vk.Create_Instance
          (p_Create_Info => Instance_Info'Address,
           p_Allocator   => System.Null_Address,
           p_Instance    => Instance_Handle'Address);
   end;

   if Instance_Result /= Vk.SUCCESS or else Instance_Handle = System.Null_Address then
      Renderer.Last_Status := Vulkan_Instance_Create_Failed;
      return Renderer.Last_Status;
   end if;

   Renderer.Instance := Instance_Handle;
   Renderer.Instance_Live := True;

   Device_Result :=
     Vk.Enumerate_Physical_Devices
       (instance         => Renderer.Instance,
        p_Physical_Device_Count => Device_Count'Address,
        p_Physical_Devices      => Devices (Devices'First)'Address);
   Renderer.Last_Physical_Devices := Device_Count;

   --  The most preferred device that draws (Device_Preference); the first
   --  listed among equals.
   if Device_Result = Vk.SUCCESS or else Device_Result = Vk.INCOMPLETE then
      declare
         Best : Natural := 0;
      begin
         for Index in 1 .. Natural'Min (Natural (Device_Count), Max_Devices) loop
            if Devices (Index) /= System.Null_Address and then Draws (Devices (Index)) then
               declare
                  Properties : aliased Vk.Physical_Device_Properties_T;
               begin
                  Vk.Get_Physical_Device_Properties (Devices (Index), Properties'Address);
                  declare
                     Name       : constant String := Name_Of (Properties);
                     Preference : constant Positive :=
                       Device_Preference (Natural (Properties.device_Type), Name);
                  begin
                     if Preference > Best then
                        Best := Preference;
                        Physical := Devices (Index);
                        Renderer.Chosen_Device_Name := Ada.Strings.Unbounded.To_Unbounded_String (Name);
                     end if;
                  end;
               end;
            end if;
         end loop;
      end;
   end if;

   if (Device_Result /= Vk.SUCCESS and then Device_Result /= Vk.INCOMPLETE)
     or else Device_Count = 0
     or else Physical = System.Null_Address
   then
      Vk.Destroy_Instance (instance => Renderer.Instance, p_Allocator => System.Null_Address);
      Renderer.Instance := System.Null_Address;
      Renderer.Instance_Live := False;
      Renderer.Last_Status := Vulkan_Device_Create_Failed;
      return Renderer.Last_Status;
   end if;

   declare
      Swapchain_Extension : aliased constant Interfaces.C.char_array :=
        Interfaces.C.To_C ("VK_KHR_swapchain");
      Subset_Extension    : aliased constant Interfaces.C.char_array := Interfaces.C.To_C (Portability_Subset);
      Subset              : constant Boolean := Offers_Extension (Physical, Portability_Subset);
      Budget_Extension    : aliased constant Interfaces.C.char_array := Interfaces.C.To_C (Memory_Budget_Extension);
      Budget              : constant Boolean := Offers_Extension (Physical, Memory_Budget_Extension);
      --  For a surface with no sRGB format (Mesa's lavapipe, headless,
      --  before 25.3): a UNORM swapchain drawn through sRGB views.
      Mutable_Extension   : aliased constant Interfaces.C.char_array :=
        Interfaces.C.To_C ("VK_KHR_swapchain_mutable_format");
      List_Extension      : aliased constant Interfaces.C.char_array := Interfaces.C.To_C ("VK_KHR_image_format_list");
      Mutable             : constant Boolean :=
        Offers_Extension (Physical, "VK_KHR_swapchain_mutable_format")
        and then Offers_Extension (Physical, "VK_KHR_image_format_list");
      Extension_Names     : aliased Address_Array (1 .. 5) := [others => System.Null_Address];
      Device_Extension_Count : Natural := 0;
      procedure Enable (Name : System.Address) is
      begin
         Device_Extension_Count := Device_Extension_Count + 1;
         Extension_Names (Device_Extension_Count) := Name;
      end Enable;
      Queue_Family        : constant Interfaces.Unsigned_32 :=
        Choose_Graphics_Queue_Family (Physical);
      Priority          : aliased Interfaces.C.C_float := 1.0;
      Queue_Create_Info : aliased Vk.Device_Queue_Create_Info_T :=
        (s_Type              => Vk.STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO,
         p_Next              => System.Null_Address,
         flags               => 0,
         queue_Family_Index  => Queue_Family,
         queue_Count         => 1,
         p_Queue_Priorities  => Priority'Address);
      Device_Info       : aliased Vk.Device_Create_Info_T :=
        (s_Type                   => Vk.STRUCTURE_TYPE_DEVICE_CREATE_INFO,
         p_Next                   => System.Null_Address,
         flags                    => 0,
         queue_Create_Info_Count  => 1,
         p_Queue_Create_Infos     => Queue_Create_Info'Address,
         enabled_Layer_Count      => 0,
         pp_Enabled_Layer_Names   => System.Null_Address,
         enabled_Extension_Count  => 0,
         pp_Enabled_Extension_Names => Extension_Names'Address,
         p_Enabled_Features       => System.Null_Address);
      Device_Handle     : aliased Vk.Device_T := System.Null_Address;
      Queue_Handle      : aliased Vk.Queue_T := System.Null_Address;
   begin
      Enable (Swapchain_Extension (Swapchain_Extension'First)'Address);
      if Subset then
         Enable (Subset_Extension (Subset_Extension'First)'Address);
      end if;
      if Budget then
         Enable (Budget_Extension (Budget_Extension'First)'Address);
      end if;
      if Mutable then
         Enable (Mutable_Extension (Mutable_Extension'First)'Address);
         Enable (List_Extension (List_Extension'First)'Address);
      end if;
      Device_Info.enabled_Extension_Count := Interfaces.Unsigned_32 (Device_Extension_Count);
      Device_Result :=
        Vk.Create_Device
          (physical_Device => Physical,
           p_Create_Info   => Device_Info'Address,
           p_Allocator     => System.Null_Address,
           p_Device        => Device_Handle'Address);

      if Device_Result /= Vk.SUCCESS or else Device_Handle = System.Null_Address then
         Vk.Destroy_Instance (instance => Renderer.Instance, p_Allocator => System.Null_Address);
         Renderer.Instance := System.Null_Address;
         Renderer.Physical_Device := System.Null_Address;
         Renderer.Instance_Live := False;
         Renderer.Last_Status := Vulkan_Device_Create_Failed;
         return Renderer.Last_Status;
      end if;

      Renderer.Physical_Device := Physical;
      Renderer.Mutable_Format := Mutable;
      --  A CPU device's memory is the process's own, under its ceiling, and
      --  Mesa's lavapipe reports the whole system's use as the process's.
      declare
         Properties : aliased Vk.Physical_Device_Properties_T;
      begin
         Vk.Get_Physical_Device_Properties (Physical, Properties'Address);
         Renderer.Memory_Budget := Budget and then Vk."/=" (Properties.device_Type, Vk.PHYSICAL_DEVICE_TYPE_CPU);
      end;
      Renderer.Device := Device_Handle;
      Renderer.Queue_Family_Index := Queue_Family;
      Vk.Get_Device_Queue
        (device             => Renderer.Device,
         queue_Family_Index => Renderer.Queue_Family_Index,
         queue_Index        => 0,
         p_Queue            => Queue_Handle'Address);
      Renderer.Graphics_Queue := Queue_Handle;
   end;

   Renderer.Device_Live := True;
   Renderer.Last_Status := Vulkan_Ready;
   return Renderer.Last_Status;
exception
   when Error : others =>
      Guikit.Errors.Note (Error, "Guikit.Vulkan");
      if Renderer.Device_Live then
         Vk.Destroy_Device (device => Renderer.Device, p_Allocator => System.Null_Address);
         Renderer.Device := System.Null_Address;
         Renderer.Graphics_Queue := System.Null_Address;
         Renderer.Device_Live := False;
      end if;

      if Renderer.Instance_Live then
         Vk.Destroy_Instance (instance => Renderer.Instance, p_Allocator => System.Null_Address);
         Renderer.Instance := System.Null_Address;
         Renderer.Instance_Live := False;
      end if;

      Renderer.Last_Status := Vulkan_Instance_Create_Failed;
      return Renderer.Last_Status;
end Initialize;
