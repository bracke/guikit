with Interfaces;
with System;

package Guikit.Device_Memory is
   --  The device memory guikit's renderers allocate, counted across every
   --  renderer in the process and kept within a limit the application sets, so a
   --  GPU is not filled by atlases, vertex, readback and multisample buffers past
   --  what the application allows. Swapchain images are held at their size,
   --  never refused. What else the driver takes for itself (pipelines, command
   --  buffers, its own bookkeeping) is counted where the driver reports what the
   --  process uses (VK_EXT_memory_budget, Note_Usage), as of its last report.

   --  Device memory size in bytes.
   subtype Amount is Interfaces.Unsigned_64;

   --  No limit: the default until Set_Limit is called.
   Unbounded : constant Amount := Amount'Last;

   --  The most blocks counted at once: a reservation past it is refused.
   Max_Blocks : constant := 256;

   --  Keep the blocks reserved from now on within Bytes. Blocks already held
   --  stay; each new reservation must fit under the new limit.
   --
   --  @param Bytes The limit, or Unbounded.
   procedure Set_Limit (Bytes : Amount);

   --  Read the current process-wide device memory budget.
   --
   --  @return The limit Set_Limit last set, or Unbounded.
   function Limit return Amount;

   --  Count both committed allocations and outstanding reservations.
   --
   --  @return The bytes held or reserved now.
   function Used return Amount;

   --  Estimate driver overhead from the most recent memory report.
   --
   --  @return What the driver last reported the process using past Used:
   --    memory it took for itself. 0 until Note_Usage reports more.
   function Driver_Extra return Amount;

   --  Take what the driver reports the process using on the device, its own
   --  blocks included: what it shows past Used counts against the limit
   --  with them from now on.
   --
   --  @param Bytes The device memory the process uses, as the driver says.
   procedure Note_Usage (Bytes : Amount);

   --  Count occupied slots in the allocation tracker.
   --
   --  @return The blocks held or reserved now.
   function Blocks return Natural;

   --  Set Bytes aside for a block about to be allocated.
   --
   --  @param Bytes The block's size.
   --  @return False, setting nothing aside, when Bytes does not fit under the
   --    limit beside what is held and Driver_Extra, or Max_Blocks are held.
   function Reserve (Bytes : Amount) return Boolean;

   --  Give back a reservation of Bytes whose allocation failed.
   --
   --  @param Bytes What Reserve was given.
   procedure Cancel (Bytes : Amount);

   --  Record the block a reservation of Bytes became, so Release can give it
   --  back. A null Handle gives the reservation back instead.
   --
   --  @param Handle The device memory handle.
   --  @param Bytes What Reserve was given.
   procedure Record_Block (Handle : System.Address; Bytes : Amount);

   --  Count Bytes the driver already gave for Handle (a swapchain's images),
   --  never refused: past the limit it leaves the next reservation no room.
   --  Not counted when Max_Blocks are held.
   --
   --  @param Handle What the bytes belong to, given back by Release.
   --  @param Bytes Their size.
   procedure Hold (Handle : System.Address; Bytes : Amount);

   --  Give back what Handle holds. A handle never recorded, null included,
   --  gives back nothing.
   --
   --  @param Handle The device memory handle about to be freed.
   procedure Release (Handle : System.Address);

end Guikit.Device_Memory;
