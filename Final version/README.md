RPI4_CACHE

# Overview
  Code to help better facilitate running of baremetal programs on RPI4
---
  the code inside of this reporitory is made to set up the cache on a raspberry pi 4 inside of bare metal to allow for a comparison between bare metal with and without cache and also pi os.
  for the code to work you must compile the cache code with a linker script. this linker script helps assign sections for the code for things like the stack cache and starting point for where executable code is. 
  The linker script is included with the code to set up the location for things like the stack data and code sections as well as the cache and more.
  To use the boot loader includ bootstrap32.s in your assembly path and replace your main codes .global _start and _start sections with main. 
  The bootstrap will then start up before your code and set up all relevant features before branching to main to allow for code exection as normal.
  along with bootstrap32.s there is also other .s files included to help with some relevant functions in bare metal these include 

  ## gpio.s
      this program allows you to set a gpio as input or output and read set or clear that gpio by naming just the pin number
      included function calls are 
        - gpio_set_function
         - this takes in a pin number in r0 and a function in r1 (o being input 1 being output)
        - gpio_set
          - this takes in a pin number in r0 and sets the gpio high
        - gpio_clear
          - this takes in a pin number in r0 and sets the gpio low
        - gpio_read(untested should work)
          - this takes in a pin number in r0 and returns pin value in r0 either 0 or 1
 --- 
  ## debugger.s
      this program allows you to add break points to your code that will dump the registers over uart and wait for user input to continue
      included functions calls are
        - uart_init
         - this function is required to be run before using debuger as it sets up uart pins to uart mode
        - debug_break
         - this function can be called at any point after uart_init has been called to dump all registers and wait for user input registers are saved except for link register as it is needed to hop back to the function call
        - debug_dump
         - this function can be called at any point after uart_init has been called to dump all registers doesn't wait for user input registers are saved except for link register as it is needed to hop back to the function call 
  ---
  ## timer.s
      this program uses the timer chip on the rpi4 to wait either a specified number of ticks or ms with more percision than normal counting loops
        included function calls are
          - timer_init
           - this function is required to be run before using timer and sets up the timing chip on rpi4
          - timer_get_ticks
           - this function allows you to read how much time is left in timer and returns the number of ticks into r0 and r1
          - timer_wait_ticks
           - this function allows you to wait a specified number of ticks in r0
          - timer_wait_msec
           - this function allows you to wait a specified number of ms in r0
  ---
  their is an included make file that allows you to make the currently stored program of MainProgram.s that shows a combination of using both function calls for gpio and timer and also manually timing and changing gpio 
  to wiggle a gpio on and off. the make file can be edited to run a different program with the same incluions on with more by editing the source list found on line 19.
