# ================================================================
#  INTERFACE (XAML) - v3
# ================================================================
Set-Splash 'Montando a interface...'
$script:XamlTexto = Convert-XamlDinamico @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Cloud Boost" Width="1280" Height="800" MinWidth="1100" MinHeight="680"
        WindowStartupLocation="CenterScreen" Background="#0E1013" FontFamily="Segoe UI Variable Text, Segoe UI" Foreground="#ECEEF2"
        UseLayoutRounding="True" TextOptions.TextFormattingMode="Ideal" RenderOptions.BitmapScalingMode="HighQuality" RenderOptions.ClearTypeHint="Enabled" TextOptions.TextRenderingMode="ClearType">
  <Window.Resources>
    <Visibility x:Key="MenuTextoVis">Visible</Visibility>
    <FontFamily x:Key="Icones">Segoe Fluent Icons, Segoe MDL2 Assets</FontFamily>
    <LinearGradientBrush x:Key="Ouro" StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#F2C46A" Offset="0"/>
      <GradientStop Color="#C98E2C" Offset="1"/>
    </LinearGradientBrush>

    <Style TargetType="ToolTip">
      <Setter Property="Foreground" Value="#ECEEF2"/>
      <Setter Property="FontSize" Value="12.5"/>
      <Setter Property="HasDropShadow" Value="False"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ToolTip">
            <Border Background="#1C2027" BorderBrush="#3A404C" BorderThickness="1" CornerRadius="8" Padding="11,6" Margin="0,4,0,0">
              <ContentPresenter TextElement.Foreground="#ECEEF2"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="#16191E"/>
      <Setter Property="BorderBrush" Value="#23272F"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="CornerRadius" Value="20"/>
      <Setter Property="Padding" Value="22"/>
      <Setter Property="Margin" Value="0,0,0,14"/>
    </Style>
    <Style x:Key="Titulo" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="Segoe UI Variable Display, Segoe UI"/>
      <Setter Property="FontSize" Value="34"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="Foreground" Value="#F6F7F9"/>
    </Style>
    <Style x:Key="Sub" TargetType="TextBlock">
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="Foreground" Value="#8B93A1"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
      <Setter Property="Margin" Value="0,6,0,22"/>
      <Setter Property="MaxWidth" Value="900"/>
      <Setter Property="HorizontalAlignment" Value="Left"/>
    </Style>
    <Style x:Key="Rotulo" TargetType="TextBlock">
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Foreground" Value="#7D8594"/>
    </Style>
    <Style x:Key="Secao" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="Segoe UI Variable Display, Segoe UI"/>
      <Setter Property="FontSize" Value="17"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Foreground" Value="#F0F2F5"/>
    </Style>

    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Foreground" Value="#ECEEF2"/>
      <Setter Property="Background" Value="#20242C"/>
      <Setter Property="BorderBrush" Value="#2E333D"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="16,9"/>
      <Setter Property="Margin" Value="0,0,8,0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="0" CornerRadius="18" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#2E333D"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="b" Property="Opacity" Value="0.8"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="b" Property="Opacity" Value="0.4"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnOuro" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Foreground" Value="{DynamicResource BtnPrimTxt}"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{DynamicResource BtnPrim}" CornerRadius="18" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Opacity" Value="0.9"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="b" Property="Opacity" Value="0.75"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="b" Property="Opacity" Value="0.4"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnBoost" TargetType="Button" BasedOn="{StaticResource BtnOuro}">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{DynamicResource BtnPrim}" CornerRadius="24" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Opacity" Value="0.9"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="b" Property="Opacity" Value="0.78"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="b" Property="Opacity" Value="0.45"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnLink" TargetType="Button">
      <Setter Property="Foreground" Value="#D9A441"/>
      <Setter Property="FontSize" Value="12.5"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <ContentPresenter x:Name="c"/>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="c" Property="Opacity" Value="0.75"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Nav" TargetType="RadioButton">
      <Setter Property="Foreground" Value="#DADDE3"/>
      <Setter Property="FontSize" Value="13.5"/>
      <Setter Property="Margin" Value="12,1"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="GroupName" Value="Nav"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Grid>
              <Border x:Name="b" Background="Transparent" CornerRadius="8" Padding="12,7">
                <Grid>
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="30"/>
                    <ColumnDefinition Width="*"/>
                  </Grid.ColumnDefinitions>
                  <TextBlock x:Name="ic" Text="{Binding Tag, RelativeSource={RelativeSource TemplatedParent}}"
                             FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="16" VerticalAlignment="Center" Foreground="#E5B256"/>
                  <ContentPresenter Grid.Column="1" VerticalAlignment="Center" Visibility="{DynamicResource MenuTextoVis}"/>
                </Grid>
              </Border>
              <Border x:Name="barra" Width="3" CornerRadius="2" HorizontalAlignment="Left" Margin="0,8" Background="#D9A441" Visibility="Hidden"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#1A1D23"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="Background" Value="#D9A441"/>
                <Setter TargetName="ic" Property="Foreground" Value="#17140E"/>
                <Setter Property="Foreground" Value="#17140E"/>
                <Setter Property="FontWeight" Value="SemiBold"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Modo" TargetType="RadioButton">
      <Setter Property="GroupName" Value="Modos"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="#ECEEF2"/>
      <Setter Property="Margin" Value="0,0,12,0"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="b" Background="#16191E" BorderBrush="#23272F" BorderThickness="1.5" CornerRadius="16">
              <Grid>
                <Canvas x:Name="fx" ClipToBounds="True" Margin="3" IsHitTestVisible="False"/>
                <ContentPresenter Margin="18,16"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="BorderBrush" Value="#4A4232"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="BorderBrush" Value="#D9A441"/>
                <Setter TargetName="b" Property="Background" Value="#1E1B14"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Visual Apple: modos como um seletor segmentado (placa clara em relevo no escolhido) -->
    <Style x:Key="ModoApple" TargetType="RadioButton">
      <Setter Property="GroupName" Value="Modos"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="#ECEEF2"/>
      <Setter Property="Margin" Value="2"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="b" Background="Transparent" CornerRadius="14">
              <Grid>
                <Canvas x:Name="fx" ClipToBounds="True" Margin="3" IsHitTestVisible="False"/>
                <ContentPresenter Margin="16,13"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#1A1D23"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="Background" Value="#2E333D"/>
                <Setter TargetName="b" Property="Effect">
                  <Setter.Value><DropShadowEffect BlurRadius="10" ShadowDepth="1.5" Direction="270" Opacity="0.35" Color="#000000" RenderingBias="Performance"/></Setter.Value>
                </Setter>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Pilula" TargetType="RadioButton">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="#C9CED8"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Margin" Value="0,0,8,0"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="b" Background="#20242C" BorderBrush="#2E333D" BorderThickness="1" CornerRadius="18" Padding="16,8">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="Background" Value="#3A3220"/>
                <Setter TargetName="b" Property="BorderBrush" Value="#D9A441"/>
                <Setter Property="Foreground" Value="#F2C46A"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Toggle" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Border x:Name="trilho" Width="46" Height="25" CornerRadius="12.5" Background="#2E333D">
              <Ellipse x:Name="bola" Width="19" Height="19" Fill="#C9CED8" HorizontalAlignment="Left" Margin="3,0"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="trilho" Property="Background" Value="{StaticResource Ouro}"/>
                <Setter TargetName="bola" Property="HorizontalAlignment" Value="Right"/>
                <Setter TargetName="bola" Property="Fill" Value="#17140E"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="trilho" Property="Opacity" Value="0.5"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Marca" TargetType="CheckBox">
      <Setter Property="Foreground" Value="#DADDE3"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Margin" Value="0,4,18,4"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Grid Background="Transparent">
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="*"/>
              </Grid.ColumnDefinitions>
              <Border x:Name="caixa" Width="20" Height="20" CornerRadius="6" Background="#12141A" BorderBrush="#3A404C" BorderThickness="1.5" VerticalAlignment="Top" Margin="0,1,0,0">
                <TextBlock x:Name="v" Text="&#xE73E;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="12" Foreground="#17140E"
                           HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Hidden"/>
              </Border>
              <ContentPresenter Grid.Column="1" Margin="10,0,0,0" VerticalAlignment="Center"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="caixa" Property="Background" Value="#D9A441"/>
                <Setter TargetName="caixa" Property="BorderBrush" Value="#D9A441"/>
                <Setter TargetName="v" Property="Visibility" Value="Visible"/>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="caixa" Property="BorderBrush" Value="#D9A441"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Barra" TargetType="ProgressBar">
      <Setter Property="Height" Value="8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ProgressBar">
            <Border CornerRadius="4" Background="#262B34" ClipToBounds="True">
              <Grid>
                <Border x:Name="PART_Track"/>
                <Border x:Name="PART_Indicator" HorizontalAlignment="Left" CornerRadius="4" Background="{TemplateBinding Foreground}"/>
              </Grid>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Setter Property="Foreground" Value="{StaticResource Ouro}"/>
    </Style>

    <Style TargetType="TextBox">
      <Setter Property="Background" Value="#101217"/>
      <Setter Property="Foreground" Value="#ECEEF2"/>
      <Setter Property="BorderBrush" Value="#2E333D"/>
      <Setter Property="CaretBrush" Value="#D9A441"/>
      <Setter Property="Padding" Value="10,8"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="10">
              <ScrollViewer x:Name="PART_ContentHost" Margin="{TemplateBinding Padding}" VerticalScrollBarVisibility="{TemplateBinding ScrollViewer.VerticalScrollBarVisibility}" HorizontalScrollBarVisibility="{TemplateBinding ScrollViewer.HorizontalScrollBarVisibility}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsKeyboardFocused" Value="True">
                <Setter TargetName="b" Property="BorderBrush" Value="#D9A441"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Amostra" TargetType="RadioButton">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Margin" Value="0,0,12,0"/>
      <Setter Property="GroupName" Value="Cor"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Grid Width="38" Height="38" Background="Transparent" UseLayoutRounding="False">
              <Ellipse x:Name="aro" Width="36" Height="36" HorizontalAlignment="Center" VerticalAlignment="Center" Stroke="Transparent" StrokeThickness="2.5"/>
              <Ellipse Width="26" Height="26" HorizontalAlignment="Center" VerticalAlignment="Center" Fill="{Binding Tag, RelativeSource={RelativeSource TemplatedParent}}"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="aro" Property="Stroke" Value="#3A404C"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="aro" Property="Stroke" Value="#ECEEF2"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <ControlTemplate x:Key="PolegarRolagem" TargetType="Thumb">
      <Border x:Name="t" CornerRadius="4" Background="#2E333D" Margin="2"/>
      <ControlTemplate.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Setter TargetName="t" Property="Background" Value="#3A404C"/>
        </Trigger>
        <Trigger Property="IsDragging" Value="True">
          <Setter TargetName="t" Property="Background" Value="#D9A441"/>
        </Trigger>
      </ControlTemplate.Triggers>
    </ControlTemplate>
    <Style TargetType="ScrollBar">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Width" Value="10"/>
      <Setter Property="MinWidth" Value="10"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Grid Background="Transparent">
              <Track x:Name="PART_Track" IsDirectionReversed="True">
                <Track.Thumb>
                  <Thumb Template="{StaticResource PolegarRolagem}"/>
                </Track.Thumb>
              </Track>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="Orientation" Value="Horizontal">
          <Setter Property="Width" Value="Auto"/>
          <Setter Property="MinWidth" Value="0"/>
          <Setter Property="Height" Value="10"/>
          <Setter Property="MinHeight" Value="10"/>
          <Setter Property="Template">
            <Setter.Value>
              <ControlTemplate TargetType="ScrollBar">
                <Grid Background="Transparent">
                  <Track x:Name="PART_Track" IsDirectionReversed="False">
                    <Track.Thumb>
                      <Thumb Template="{StaticResource PolegarRolagem}"/>
                    </Track.Thumb>
                  </Track>
                </Grid>
              </ControlTemplate>
            </Setter.Value>
          </Setter>
        </Trigger>
      </Style.Triggers>
    </Style>
  </Window.Resources>

  <Grid x:Name="Raiz" Opacity="0">
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="Auto"/>
      <ColumnDefinition Width="*"/>
    </Grid.ColumnDefinitions>
    <Rectangle x:Name="FundoJanela" Grid.ColumnSpan="2" Fill="#0E1013" IsHitTestVisible="False"/>

    <!-- ================= MENU LATERAL ================= -->
    <Border x:Name="Menu" Width="256" Background="Transparent" BorderBrush="#1D2026" BorderThickness="0,0,1,0">
      <Grid>
      <Border x:Name="MenuFundo" Background="#121418" IsHitTestVisible="False"/>
      <DockPanel>
        <Grid x:Name="LogoArea" DockPanel.Dock="Top" Margin="17,24,17,20" Background="Transparent" Cursor="Hand" ToolTip="Voltar ao Painel">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="*"/>
          </Grid.ColumnDefinitions>
          <Border x:Name="LogoTile" Width="44" Height="44" CornerRadius="13">
            <Border.Background>
              <LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#5BD8FE" Offset="0"/><GradientStop Color="#1F6FE5" Offset="1"/></LinearGradientBrush>
            </Border.Background>
            <Border.Effect>
              <DropShadowEffect Color="#2F8CFE" BlurRadius="22" ShadowDepth="0" Opacity="0.4"/>
            </Border.Effect>
            <Grid Width="44" Height="44">
              <Ellipse Width="13" Height="13" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="10,18.5,0,0" Fill="#FEFEFE"/>
              <Ellipse Width="17" Height="17" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="15,11,0,0" Fill="#FEFEFE"/>
              <Ellipse Width="12" Height="12" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="24.5,19.5,0,0" Fill="#FEFEFE"/>
              <Rectangle Width="14" Height="7.5" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="16.5,24,0,0" Fill="#FEFEFE"/>
              <Path Data="M 23.6,18 L 26.6,18 L 24.3,22.4 L 26.7,22.4 L 21.1,30 L 22.3,24.7 L 19.8,24.7 Z" Fill="#1F6FE5" Stroke="#1F6FE5" StrokeThickness="0.7" StrokeLineJoin="Round"/>
            </Grid>
          </Border>
          <StackPanel x:Name="LogoTextos" Grid.Column="1" Margin="13,0,0,0" VerticalAlignment="Center">
            <TextBlock FontSize="19" Foreground="#FFFFFF">
              <Run Text="Cloud" FontWeight="Bold"/><Run Text=" Boost" FontWeight="Light" Foreground="#3C9BFE"/>
            </TextBlock>
            <TextBlock x:Name="TxtVersao" Text="versão 2.0" FontSize="11" Foreground="#6E7684" Margin="1,1,0,0"/>
          </StackPanel>
        </Grid>

        <Border x:Name="ModoAtualCard" DockPanel.Dock="Bottom" Margin="16,8,16,16" Padding="16,13" CornerRadius="14" Background="#181B21" BorderBrush="#23272F" BorderThickness="1">
          <Grid>
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <StackPanel>
              <TextBlock Text="Modo atual" Style="{StaticResource Rotulo}"/>
              <StackPanel Orientation="Horizontal" Margin="0,5,0,0">
                <Grid Width="9" Height="9" VerticalAlignment="Center" Margin="0,0,8,0">
                  <Ellipse x:Name="DotHalo" Width="9" Height="9" Fill="{Binding Fill, ElementName=DotModo}" Opacity="0" RenderTransformOrigin="0.5,0.5" IsHitTestVisible="False">
                    <Ellipse.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Ellipse.RenderTransform>
                  </Ellipse>
                  <Ellipse x:Name="DotModo" Width="9" Height="9" Fill="#5AA9F0"/>
                </Grid>
                <TextBlock x:Name="TxtModoLateral" Text="Equilíbrio" FontSize="14" FontWeight="SemiBold"/>
              </StackPanel>
            </StackPanel>
            <Button x:Name="BtnModoLateral" Grid.Column="1" Style="{StaticResource BtnLink}" Content="Trocar" VerticalAlignment="Center"/>
          </Grid>
        </Border>
        <Button x:Name="BtnMenu" DockPanel.Dock="Bottom" Margin="0,2,0,6" HorizontalAlignment="Center" Cursor="Hand" ToolTip="Recolher o menu" Focusable="False">
          <Button.Template><ControlTemplate TargetType="Button"><ContentPresenter/></ControlTemplate></Button.Template>
          <Border x:Name="MenuPill" Width="30" Height="30" CornerRadius="15" Background="Transparent">
            <Grid>
              <TextBlock x:Name="IcoMenu" Text="&#xE76B;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#8B93A1" HorizontalAlignment="Center" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
              <TextBlock x:Name="TxtMenu" Visibility="Collapsed"/>
            </Grid>
          </Border>
        </Button>

        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel>
            <TextBlock Text="Principal" Style="{StaticResource Rotulo}" Visibility="{DynamicResource MenuTextoVis}" Margin="28,2,0,6"/>
            <RadioButton x:Name="NavPainel" Style="{StaticResource Nav}" Tag="&#xE80F;" Content="Painel" IsChecked="True"/>
            <RadioButton x:Name="NavPC" Style="{StaticResource Nav}" Tag="&#xE7F4;" Content="Meu PC e Check-up"/>
            <RadioButton x:Name="NavRaioX" Style="{StaticResource Nav}" Tag="&#xE721;" Content="Raio-X do PC"/>
            <RadioButton x:Name="NavIA" Style="{StaticResource Nav}" Tag="&#xE8BD;" Content="Assistente"/>
            <RadioButton x:Name="NavMonitor" Style="{StaticResource Nav}" Tag="&#xE9D9;" Content="Monitor em tempo real"/>
            <TextBlock Text="Otimizar" Style="{StaticResource Rotulo}" Visibility="{DynamicResource MenuTextoVis}" Margin="28,16,0,6"/>
            <RadioButton x:Name="NavTweaks" Style="{StaticResource Nav}" Tag="&#xE945;" Content="Otimizações"/>
            <RadioButton x:Name="NavStartup" Style="{StaticResource Nav}" Tag="&#xE7E8;" Content="Inicialização"/>
            <RadioButton x:Name="NavBloat" Style="{StaticResource Nav}" Tag="&#xE74D;" Content="Apps desnecessários"/>
            <RadioButton x:Name="NavPrio" Style="{StaticResource Nav}" Tag="&#xE8CB;" Content="Prioridade de programas"/>
            <RadioButton x:Name="NavJogos" Style="{StaticResource Nav}" Tag="&#xE7FC;" Content="Jogos"/>
            <RadioButton x:Name="NavInputLag" Style="{StaticResource Nav}" Tag="&#xE962;" Content="Input lag"/>
            <TextBlock Text="Ferramentas" Style="{StaticResource Rotulo}" Visibility="{DynamicResource MenuTextoVis}" Margin="28,16,0,6"/>
            <RadioButton x:Name="NavLimpeza" Style="{StaticResource Nav}" Tag="&#xEA99;" Content="Limpeza"/>
            <RadioButton x:Name="NavManut" Style="{StaticResource Nav}" Tag="&#xE90F;" Content="Manutenção"/>
            <RadioButton x:Name="NavDrivers" Style="{StaticResource Nav}" Tag="&#xE964;" Content="Drivers"/>
            <RadioButton x:Name="NavInstalar" Style="{StaticResource Nav}" Tag="&#xE896;" Content="Instalar programas"/>
            <RadioButton x:Name="NavReparo" Style="{StaticResource Nav}" Tag="&#xE90F;" Content="Reparo do Windows"/>
            <RadioButton x:Name="NavPlugins" Style="{StaticResource Nav}" Tag="&#xEA86;" Content="Plugins"/>
            <RadioButton x:Name="NavBench" Style="{StaticResource Nav}" Tag="&#xE9D9;" Content="Benchmark"/>
            <RadioButton x:Name="NavHistDes" Style="{StaticResource Nav}" Tag="&#xE9D2;" Content="Histórico de desempenho"/>
            <RadioButton x:Name="NavVelocidade" Style="{StaticResource Nav}" Tag="&#xEC4A;" Content="Teste de velocidade"/>
            <RadioButton x:Name="NavRede" Style="{StaticResource Nav}" Tag="&#xE774;" Content="Rede e ping"/>
            <TextBlock Text="Sistema" Style="{StaticResource Rotulo}" Visibility="{DynamicResource MenuTextoVis}" Margin="28,16,0,6"/>
            <RadioButton x:Name="NavPerfis" Style="{StaticResource Nav}" Tag="&#xE77B;" Content="Meu perfil"/>
            <RadioButton x:Name="NavFormatacao" Style="{StaticResource Nav}" Tag="&#xE7B8;" Content="Formatação guiada"/>
            <RadioButton x:Name="NavRestaurar" Style="{StaticResource Nav}" Tag="&#xE81C;" Content="Restauração"/>
          </StackPanel>
        </ScrollViewer>
      </DockPanel>
      </Grid>
    </Border>

    <!-- ================= CONTEÚDO ================= -->
    <Grid x:Name="Conteudo" Grid.Column="1">
      <Grid.RowDefinitions>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>
      <Rectangle x:Name="BordaRolagem" Panel.ZIndex="5" Height="26" VerticalAlignment="Top" Margin="0,0,14,0" Fill="#0E1013" IsHitTestVisible="False" Visibility="Collapsed">
        <Rectangle.OpacityMask>
          <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
            <GradientStop Color="#FF000000" Offset="0"/>
            <GradientStop Color="#00000000" Offset="1"/>
          </LinearGradientBrush>
        </Rectangle.OpacityMask>
      </Rectangle>
      <ScrollViewer x:Name="Rolagem" VerticalScrollBarVisibility="Auto">
        <Grid Margin="40,32,40,12">

          <!-- ========== PAINEL ========== -->
          <StackPanel x:Name="PagPainel">
            <DockPanel>
              <StackPanel DockPanel.Dock="Right" VerticalAlignment="Center">
              <UniformGrid Columns="2" HorizontalAlignment="Stretch">
                <Button x:Name="BtnRapLimpar" Style="{StaticResource Btn}" Margin="0,0,4,0">
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Text="&#xEA99;" FontFamily="{StaticResource Icones}" Margin="0,3,8,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                    <TextBlock Text="Limpeza rápida" VerticalAlignment="Center"/>
                  </StackPanel>
                </Button>
                <Button x:Name="BtnRapCheck" Style="{StaticResource Btn}" Margin="4,0,0,0">
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Text="&#xE9D9;" FontFamily="{StaticResource Icones}" Margin="0,3,8,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                    <TextBlock Text="Check-up" VerticalAlignment="Center"/>
                  </StackPanel>
                </Button>
              </UniformGrid>
                <Button x:Name="BtnPainelAtu" Style="{StaticResource Btn}" Margin="0,8,0,0" HorizontalAlignment="Stretch">
                  <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                    <TextBlock x:Name="IcoPainelAtu" Text="&#xE895;" FontFamily="{StaticResource Icones}" Width="16" Height="16" TextAlignment="Center" LineHeight="16" LineStackingStrategy="BlockLineHeight" VerticalAlignment="Center" Margin="0,3,8,0" RenderTransformOrigin="0.5,0.5">
                      <TextBlock.RenderTransform><RotateTransform x:Name="GiroPainelAtu" Angle="0"/></TextBlock.RenderTransform>
                    </TextBlock>
                    <TextBlock x:Name="TxtPainelAtu" Text="Procurar atualização" VerticalAlignment="Center"/>
                  </StackPanel>
                </Button>
              </StackPanel>
              <StackPanel>
                <TextBlock x:Name="TxtOla" Text="Olá!" Style="{StaticResource Titulo}"/>
                <TextBlock x:Name="TxtOlaSub" Text="A plataforma completa de otimização do seu PC." Style="{StaticResource Sub}" Margin="0,4,0,20"/>
              </StackPanel>
            </DockPanel>

            <Border x:Name="IaCard" Style="{StaticResource Card}" Padding="20,16" BorderBrush="#4A4232" Visibility="Collapsed">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="Auto"/>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <Border Width="46" Height="46" CornerRadius="23" Background="{StaticResource Ouro}" VerticalAlignment="Top">
                  <TextBlock Text="&#xE99A;" FontFamily="{StaticResource Icones}" FontSize="22" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                </Border>
                <StackPanel Grid.Column="1" Margin="16,0,20,0" VerticalAlignment="Center">
                  <TextBlock Text="Cloud IA" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                  <TextBlock x:Name="IaTexto" Text="" FontSize="14" TextWrapping="Wrap" Margin="0,4,0,0" LineHeight="20"/>
                </StackPanel>
                <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
                  <Button x:Name="BtnIaPerfil" Style="{StaticResource BtnOuro}" Content="Montar meu perfil"/>
                  <Button x:Name="BtnIaVer" Style="{StaticResource Btn}" Content="Ver análise"/>
                  <Button x:Name="BtnIaFechar" Style="{StaticResource BtnLink}" Content="Agora não" VerticalAlignment="Center" Margin="6,0,0,0"/>
                </StackPanel>
              </Grid>
            </Border>

            <Border x:Name="AtuCard" Style="{StaticResource Card}" BorderBrush="#2E4A66" Background="#141C26" Visibility="Collapsed" Margin="0,0,0,18">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <Border Width="42" Height="42" CornerRadius="21" VerticalAlignment="Center" Margin="0,0,16,0">
                  <Border.Background><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#5BD8FE" Offset="0"/><GradientStop Color="#1F6FE5" Offset="1"/></LinearGradientBrush></Border.Background>
                  <TextBlock x:Name="AtuIcone" Text="&#xE896;" FontFamily="{StaticResource Icones}" FontSize="18" Foreground="#FEFEFE" HorizontalAlignment="Center" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                </Border>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                  <TextBlock x:Name="AtuRotulo" Text="Atualização" Style="{StaticResource Rotulo}" Foreground="#5AA9F0"/>
                  <TextBlock x:Name="AtuTitulo" Text="" FontSize="14.5" FontWeight="SemiBold" Margin="0,3,0,0" TextWrapping="Wrap"/>
                  <TextBlock x:Name="AtuTexto" Text="" Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,2,0,0"/>
                </StackPanel>
                <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" Margin="16,0,0,0">
                  <Button x:Name="BtnAtuAgora" Style="{StaticResource BtnOuro}" Content="Reiniciar agora"/>
                  <Button x:Name="BtnAtuDepois" Style="{StaticResource Btn}" Content="Depois" Margin="0"/>
                </StackPanel>
              </Grid>
            </Border>

            <Border x:Name="SugCard" Style="{StaticResource Card}" BorderBrush="#2E4A66" Background="#141C26" Visibility="Collapsed" Margin="0,0,0,18">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <Border Width="42" Height="42" CornerRadius="21" Background="#1B2836" VerticalAlignment="Center" Margin="0,0,16,0">
                  <TextBlock x:Name="SugIcone" Text="&#xE945;" FontFamily="{StaticResource Icones}" FontSize="18" Foreground="#5AA9F0" HorizontalAlignment="Center" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                </Border>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                  <TextBlock Text="Sugestão da Cloud IA" Style="{StaticResource Rotulo}" Foreground="#5AA9F0"/>
                  <TextBlock x:Name="SugTitulo" Text="" FontSize="14.5" FontWeight="SemiBold" Margin="0,3,0,0" TextWrapping="Wrap"/>
                  <TextBlock x:Name="SugTexto" Text="" Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,2,0,0"/>
                </StackPanel>
                <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" Margin="16,0,0,0">
                  <Button x:Name="BtnSugAplicar" Style="{StaticResource BtnOuro}" Content="Fazer isso"/>
                  <Button x:Name="BtnSugIgnorar" Style="{StaticResource Btn}" Content="Agora não"/>
                  <Button x:Name="BtnSugNunca" Style="{StaticResource BtnLink}" Content="Não sugerir isso" VerticalAlignment="Center" Margin="6,0,0,0"/>
                </StackPanel>
              </Grid>
            </Border>

            <TextBlock Text="Modo de desempenho" Style="{StaticResource Rotulo}" Margin="2,0,0,10"/>
            <Border x:Name="ModosBandeja" Margin="0,0,0,18">
            <UniformGrid x:Name="ModosGrade" Columns="5" Margin="0,0,-12,0">
              <RadioButton x:Name="ModoEconomia" Style="{StaticResource Modo}" Tag="economia">
                <StackPanel>
                  <TextBlock Text="&#xEBAA;" FontFamily="{StaticResource Icones}" FontSize="21" Foreground="#3DD68C" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                  <TextBlock Text="Economia" FontSize="15" FontWeight="SemiBold" Margin="0,9,0,3"/>
                  <TextBlock Text="Bateria rende mais e o PC esquenta menos." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                </StackPanel>
              </RadioButton>
              <RadioButton x:Name="ModoEquilibrio" Style="{StaticResource Modo}" Tag="equilibrio">
                <StackPanel>
                  <TextBlock Text="&#xE9F5;" FontFamily="{StaticResource Icones}" FontSize="21" Foreground="#5AA9F0" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                  <TextBlock Text="Equilíbrio" FontSize="15" FontWeight="SemiBold" Margin="0,9,0,3"/>
                  <TextBlock Text="O dia a dia: rápido quando precisa." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                </StackPanel>
              </RadioButton>
              <RadioButton x:Name="ModoDesempenho" Style="{StaticResource Modo}" Tag="desempenho">
                <StackPanel>
                  <TextBlock Text="&#xE945;" FontFamily="{StaticResource Icones}" FontSize="21" Foreground="#F8D24E" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                  <TextBlock Text="Desempenho" FontSize="15" FontWeight="SemiBold" Margin="0,9,0,3"/>
                  <TextBlock Text="Processador sempre pronto. Ideal na tomada." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                </StackPanel>
              </RadioButton>
              <RadioButton x:Name="ModoTurbo" Style="{StaticResource Modo}" Tag="turbo">
                <StackPanel>
                  <TextBlock Text="&#xEC4A;" FontFamily="{StaticResource Icones}" FontSize="21" Foreground="#F0616D" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                  <TextBlock Text="Turbo" FontSize="15" FontWeight="SemiBold" Margin="0,9,0,3"/>
                  <TextBlock Text="Tudo no máximo e memória limpa." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                </StackPanel>
              </RadioButton>
              <RadioButton x:Name="ModoGamer" Style="{StaticResource Modo}" Tag="gamer">
                <StackPanel>
                  <TextBlock Text="&#xE7FC;" FontFamily="{StaticResource Icones}" FontSize="21" Foreground="#FF3EDB" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                  <TextBlock Text="Gamer" FontSize="15" FontWeight="SemiBold" Margin="0,9,0,3"/>
                  <TextBlock Text="Visual RGB, jogos otimizados e FPS na tela." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                </StackPanel>
              </RadioButton>
            </UniformGrid>
            </Border>

            <Grid>
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="16"/>
                <ColumnDefinition Width="320"/>
              </Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}" Padding="28,24">
                <Grid>
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="*"/>
                  </Grid.ColumnDefinitions>
                  <Grid Width="200" Height="200">
                    <Ellipse Stroke="#20242B" StrokeThickness="14"/>
                    <Path x:Name="ArcoScore" Stroke="#D9A441" StrokeThickness="14" StrokeStartLineCap="Round" StrokeEndLineCap="Round">
                      
                    </Path>
                    <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
                      <TextBlock x:Name="TxtScore" Text="0" FontSize="54" FontWeight="Bold" HorizontalAlignment="Center"/>
                      <TextBlock x:Name="TxtScoreRotulo" Text="" FontSize="13" Foreground="#8B93A1" HorizontalAlignment="Center" Margin="0,-4,0,0"/>
                    </StackPanel>
                  </Grid>
                  <StackPanel Grid.Column="1" Margin="30,0,0,0" VerticalAlignment="Center">
                    <TextBlock Text="Pontuação do PC" Style="{StaticResource Rotulo}" Cursor="Help" ToolTip="Como funciona: de 0 a 100, é a parte das otimizações recomendadas para ESTE PC que está ligada. Ex.: 21 de 21 ligadas = 100. As que não servem para o seu hardware, as opcionais e as que o Windows bloqueia não contam. Não mede velocidade: para medir, use o Benchmark."/>
                    <TextBlock x:Name="TxtScoreTitulo" Text="" FontSize="22" FontWeight="SemiBold" Margin="0,6,0,4" TextWrapping="Wrap"/>
                    <TextBlock x:Name="TxtScoreInfo" Text="" Foreground="#8B93A1" FontSize="13" TextWrapping="Wrap"/>
                    <Button x:Name="BtnBoost" Style="{StaticResource BtnBoost}" FontSize="15.5" Padding="30,13" Margin="0,20,0,0" HorizontalAlignment="Left">
                      <StackPanel Orientation="Horizontal">
                        <TextBlock Text="&#xE945;" FontFamily="{StaticResource Icones}" FontSize="17" Margin="0,3,9,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                        <TextBlock Text="Boost agora" VerticalAlignment="Center"/>
                      </StackPanel>
                    </Button>
                    <TextBlock Text="Cria um ponto de restauração antes. Tudo pode ser desfeito." Foreground="#6E7684" FontSize="11.5" Margin="2,10,0,0" TextWrapping="Wrap"/>
                  </StackPanel>
                </Grid>
              </Border>
              <Border Grid.Column="2" Style="{StaticResource Card}" Padding="22,20">
                <StackPanel>
                  <DockPanel>
                    <CheckBox x:Name="ChkAutoRam" DockPanel.Dock="Right" Style="{StaticResource Toggle}" ToolTip="Liberar memória sozinho quando passar de 85%"/>
                    <TextBlock Text="Memória RAM" Style="{StaticResource Rotulo}" VerticalAlignment="Center"/>
                  </DockPanel>
                  <Grid Margin="0,6,0,0">
                    <TextBlock x:Name="TxtRam" Text="..." FontSize="34" FontWeight="Bold" VerticalAlignment="Center"/>
                    <Canvas x:Name="RamPente" Width="132" Height="38" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                  </Grid>
                  <TextBlock x:Name="TxtRamInfo" Text="" Foreground="#8B93A1" FontSize="12.5"/>
                  <ProgressBar x:Name="BarRam" Style="{StaticResource Barra}" Margin="0,12,0,0" Maximum="100"/>
                  <TextBlock x:Name="TxtAutoRam" Text="Automático desligado" Foreground="#6E7684" FontSize="11.5" Margin="0,10,0,0"/>
                  <Button x:Name="BtnLimparRam" Style="{StaticResource Btn}" Content="Liberar memória agora" HorizontalAlignment="Stretch" Margin="0,16,0,0" Padding="14,10"/>
                </StackPanel>
              </Border>
            </Grid>

            <UniformGrid Columns="3" Margin="0,0,-14,0">
              <Border Style="{StaticResource Card}" Padding="20,16" Margin="0,0,14,14">
                <DockPanel>
                  <Button x:Name="BtnIrLimpeza" DockPanel.Dock="Right" Style="{StaticResource BtnLink}" Content="Limpar ›" VerticalAlignment="Center"/>
                  <StackPanel>
                    <TextBlock Text="Para limpar" Style="{StaticResource Rotulo}"/>
                    <TextBlock x:Name="TxtLixo" Text="..." FontSize="22" FontWeight="Bold" Margin="0,5,0,0"/>
                  </StackPanel>
                </DockPanel>
              </Border>
              <Border Style="{StaticResource Card}" Padding="20,16" Margin="0,0,14,14">
                <DockPanel>
                  <Button x:Name="BtnCriarPonto" DockPanel.Dock="Right" Style="{StaticResource BtnLink}" Content="Criar ponto ›" VerticalAlignment="Center"/>
                  <StackPanel>
                    <TextBlock Text="Restauração" Style="{StaticResource Rotulo}"/>
                    <TextBlock x:Name="TxtPontos" Text="..." FontSize="22" FontWeight="Bold" Margin="0,5,0,0"/>
                  </StackPanel>
                </DockPanel>
              </Border>
              <Border Style="{StaticResource Card}" Padding="20,16" Margin="0,0,14,14">
                <DockPanel>
                  <Button x:Name="BtnIrVelocidade" DockPanel.Dock="Right" Style="{StaticResource BtnLink}" Content="Testar ›" VerticalAlignment="Center"/>
                  <StackPanel>
                    <TextBlock Text="Internet" Style="{StaticResource Rotulo}"/>
                    <TextBlock x:Name="TxtNet" Text="Ainda não testada" FontSize="15" FontWeight="SemiBold" Margin="0,7,0,0" TextTrimming="CharacterEllipsis"/>
                  </StackPanel>
                </DockPanel>
              </Border>
            </UniformGrid>

            <Border Style="{StaticResource Card}" Padding="24,18">
              <UniformGrid Columns="6">
                <StackPanel>
                  <TextBlock Text="Processador" Style="{StaticResource Rotulo}"/>
                  <TextBlock x:Name="PnCpu" Text="-" FontSize="21" FontWeight="SemiBold" Margin="0,4,0,0"/>
                </StackPanel>
                <StackPanel>
                  <TextBlock Text="Frequência" Style="{StaticResource Rotulo}"/>
                  <TextBlock x:Name="PnClock" Text="-" FontSize="21" FontWeight="SemiBold" Margin="0,4,0,0"/>
                </StackPanel>
                <StackPanel>
                  <TextBlock Text="Disco" Style="{StaticResource Rotulo}"/>
                  <TextBlock x:Name="PnDisco" Text="-" FontSize="21" FontWeight="SemiBold" Margin="0,4,0,0"/>
                </StackPanel>
                <StackPanel>
                  <TextBlock Text="Vídeo" Style="{StaticResource Rotulo}"/>
                  <TextBlock x:Name="PnGpu" Text="-" FontSize="21" FontWeight="SemiBold" Margin="0,4,0,0"/>
                </StackPanel>
                <StackPanel>
                  <TextBlock Text="Energia" Style="{StaticResource Rotulo}"/>
                  <TextBlock x:Name="PnEnergia" Text="-" FontSize="21" FontWeight="SemiBold" Margin="0,4,0,0" TextTrimming="CharacterEllipsis"/>
                </StackPanel>
                <StackPanel>
                  <TextBlock Text="Ligado há" Style="{StaticResource Rotulo}"/>
                  <TextBlock x:Name="PnUptime" Text="-" FontSize="21" FontWeight="SemiBold" Margin="0,4,0,0"/>
                </StackPanel>
              </UniformGrid>
            </Border>

            <!-- Ganhos reais: tudo medido no próprio PC -->
            <Border Style="{StaticResource Card}" Padding="24,20">
              <StackPanel>
                <DockPanel Margin="0,0,0,14">
                  <TextBlock x:Name="GnDesde" DockPanel.Dock="Right" Foreground="#6E7684" FontSize="12" VerticalAlignment="Center"/>
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Text="&#xE9D9;" FontFamily="{StaticResource Icones}" FontSize="16" Foreground="#D9A441" VerticalAlignment="Center" Margin="0,1,10,0" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                    <TextBlock Text="Ganhos reais no seu PC" Style="{StaticResource Secao}" VerticalAlignment="Center"/>
                    <Border CornerRadius="7" Padding="8,2" Margin="10,0,0,0" Background="#16291F" VerticalAlignment="Center">
                      <TextBlock Text="MEDIDO, NÃO ESTIMADO" FontSize="10.5" FontWeight="Bold" Foreground="#3DD68C"/>
                    </Border>
                  </StackPanel>
                </DockPanel>
                <UniformGrid Columns="4">
                  <StackPanel HorizontalAlignment="Center">
                    <TextBlock Text="Ligar o Windows" Style="{StaticResource Rotulo}" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="GnBoot" Text="-" FontSize="21" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,5,0,2"/>
                    <TextBlock x:Name="GnBootInfo" Text="" FontSize="11.5" Foreground="#8B93A1" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap" MaxWidth="190"/>
                  </StackPanel>
                  <StackPanel HorizontalAlignment="Center">
                    <TextBlock Text="Memória liberada" Style="{StaticResource Rotulo}" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="GnRam" Text="-" FontSize="21" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,5,0,2"/>
                    <TextBlock x:Name="GnRamInfo" Text="" FontSize="11.5" Foreground="#8B93A1" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap" MaxWidth="190"/>
                  </StackPanel>
                  <StackPanel HorizontalAlignment="Center">
                    <TextBlock Text="Espaço limpo" Style="{StaticResource Rotulo}" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="GnLimpo" Text="-" FontSize="21" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,5,0,2"/>
                    <TextBlock x:Name="GnLimpoInfo" Text="" FontSize="11.5" Foreground="#8B93A1" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap" MaxWidth="190"/>
                  </StackPanel>
                  <StackPanel HorizontalAlignment="Center">
                    <TextBlock Text="Fora da inicialização" Style="{StaticResource Rotulo}" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="GnStartup" Text="-" FontSize="21" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,5,0,2"/>
                    <TextBlock x:Name="GnStartupInfo" Text="" FontSize="11.5" Foreground="#8B93A1" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap" MaxWidth="190"/>
                  </StackPanel>
                </UniformGrid>
                <Border Margin="0,16,0,0" Padding="14,11" CornerRadius="12" Background="#1E1B14">
                  <DockPanel>
                    <TextBlock x:Name="GnModoIcone" Text="&#xE945;" FontFamily="{StaticResource Icones}" FontSize="14" Foreground="#E5B256" VerticalAlignment="Top" Margin="0,2,10,0" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                    <TextBlock x:Name="GnModo" Text="" FontSize="12.5" Foreground="#C9CED8" TextWrapping="Wrap"/>
                  </DockPanel>
                </Border>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== MEU PC ========== -->
          <StackPanel x:Name="PagPC" Visibility="Collapsed">
            <TextBlock Text="Meu PC e Check-up" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Cada peça da sua máquina, o que dá para melhorar e o que está fora do lugar." Style="{StaticResource Sub}"/>
            <Border x:Name="Pc3DCard" Style="{StaticResource Card}" Padding="0" Height="250" ClipToBounds="True">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="430"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <Ellipse Width="270" Height="34" VerticalAlignment="Bottom" Margin="0,0,0,24" IsHitTestVisible="False">
                  <Ellipse.Fill>
                    <RadialGradientBrush><GradientStop Color="#99000000" Offset="0"/><GradientStop Color="#00000000" Offset="1"/></RadialGradientBrush>
                  </Ellipse.Fill>
                </Ellipse>
                <Border x:Name="Pc3DHost" Background="Transparent" ToolTip="Arraste para girar"/>
                <StackPanel Grid.Column="1" VerticalAlignment="Center" Margin="0,0,30,0">
                  <TextBlock Text="Seu computador" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                  <TextBlock x:Name="Pc3DNome" Text="Lendo..." FontSize="26" FontWeight="Bold" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  <TextBlock x:Name="Pc3DSub" Text="" Foreground="#8B93A1" FontSize="13" TextWrapping="Wrap" LineHeight="20" Margin="0,8,0,0"/>
                  <TextBlock Text="Arraste o modelo para girar" Foreground="#6E7684" FontSize="11.5" Margin="0,14,0,0"/>
                </StackPanel>
              </Grid>
            </Border>
            <UniformGrid x:Name="PcPecas" Columns="5"/>
            <Grid Margin="0,0,0,0">
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="16"/>
                <ColumnDefinition Width="*"/>
              </Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Dá para fazer upgrade?" Style="{StaticResource Secao}"/>
                  <TextBlock Text="O que pode ser trocado ou adicionado neste PC." Foreground="#8B93A1" FontSize="12.5" Margin="0,3,0,12"/>
                  <StackPanel x:Name="PcUpgrade">
                    <TextBlock Text="Analisando..." Foreground="#8B93A1"/>
                  </StackPanel>
                </StackPanel>
              </Border>
              <Border Grid.Column="2" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Está no máximo?" Style="{StaticResource Secao}"/>
                  <TextBlock Text="Quanto do potencial do hardware o Windows está aproveitando." Foreground="#8B93A1" FontSize="12.5" Margin="0,3,0,12"/>
                  <Grid>
                    <Grid.ColumnDefinitions>
                      <ColumnDefinition Width="Auto"/>
                      <ColumnDefinition Width="*"/>
                    </Grid.ColumnDefinitions>
                    <Grid Width="118" Height="118" VerticalAlignment="Top">
                      <Ellipse Stroke="#20242B" StrokeThickness="10"/>
                      <Path x:Name="PotArco" Stroke="#3DD68C" StrokeThickness="10" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                      <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
                        <TextBlock x:Name="PotPct" Text="-" FontSize="28" FontWeight="Bold" HorizontalAlignment="Center"/>
                        <TextBlock Text="Do potencial" Style="{StaticResource Rotulo}" FontSize="9" HorizontalAlignment="Center"/>
                      </StackPanel>
                    </Grid>
                    <StackPanel x:Name="PotLista" Grid.Column="1" Margin="20,0,0,0"/>
                  </Grid>
                </StackPanel>
              </Border>
            </Grid>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <WrapPanel DockPanel.Dock="Right" VerticalAlignment="Top">
                    <RadioButton x:Name="CmpConsoles" Style="{StaticResource Pilula}" GroupName="Cmp" Content="Consoles e PCs" IsChecked="True"/>
                    <RadioButton x:Name="CmpJogos" Style="{StaticResource Pilula}" GroupName="Cmp" Content="Jogos"/>
                    <RadioButton x:Name="CmpProgramas" Style="{StaticResource Pilula}" GroupName="Cmp" Content="Programas" Margin="0"/>
                  </WrapPanel>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Comparar meu PC" Style="{StaticResource Secao}"/>
                    <TextBlock Text="Com o que ele se parece e o que roda bem nele." Foreground="#8B93A1" FontSize="12.5" Margin="0,3,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Border Margin="0,14,0,0" Padding="14,11" CornerRadius="12" Background="#1E1B14">
                  <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                    <TextBlock Text="&#xE99A;" FontFamily="{StaticResource Icones}" FontSize="15" Foreground="#E5B256" Margin="0,1,10,0" VerticalAlignment="Top" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                    <TextBlock x:Name="CmpResumo" Grid.Column="1" Text="Analisando as peças..." Foreground="#E5B256" FontSize="13" TextWrapping="Wrap" LineHeight="19"/>
                  </Grid>
                </Border>
                <StackPanel x:Name="CmpPanel" Margin="0,14,0,0"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnPcAtualizar" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Verificar de novo" Margin="0"/>
                  <TextBlock Text="Check-up" Style="{StaticResource Secao}" VerticalAlignment="Center"/>
                </DockPanel>
                <StackPanel x:Name="CheckupPanel" Margin="0,12,0,0">
                  <TextBlock Text="Analisando..." Foreground="#8B93A1"/>
                </StackPanel>
              </StackPanel>
            </Border>
            <StackPanel x:Name="PcPanel"/>
          </StackPanel>

          <!-- ========== MONITOR ========== -->
          <StackPanel x:Name="PagMonitor" Visibility="Collapsed">
            <TextBlock Text="Monitor em tempo real" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Painel de controle do hardware, atualizado a cada segundo. Só mede com esta tela aberta, para não pesar." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}" Padding="26,26" Background="#101216">
              <UniformGrid Columns="3">
                <StackPanel HorizontalAlignment="Center">
                  <Grid Width="180" Height="180">
                    <Ellipse Stroke="#20242B" StrokeThickness="10"/>
                    <Ellipse Stroke="#23272F" StrokeThickness="1" Margin="20" StrokeDashArray="2 4"/>
                    <Ellipse x:Name="AnelCpu" Stroke="#E5B256" StrokeThickness="10" StrokeDashCap="Round" StrokeDashArray="53.407 53.407" StrokeDashOffset="53.407" RenderTransformOrigin="0.5,0.5">
                      <Ellipse.RenderTransform><RotateTransform Angle="-90"/></Ellipse.RenderTransform>
                    </Ellipse>
                    <Grid HorizontalAlignment="Center" VerticalAlignment="Center">
                      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                      <TextBlock x:Name="MonCpu" Text="-" FontSize="38" FontWeight="Bold" HorizontalAlignment="Center" TextAlignment="Center"/>
                      <TextBlock Grid.Row="1" Text="Processador" Style="{StaticResource Rotulo}" HorizontalAlignment="Center" TextAlignment="Center" Margin="0,-2,0,0"/>
                    </Grid>
                  </Grid>
                  <TextBlock x:Name="MonCpuInfo" Text="" Foreground="#8B93A1" FontSize="12.5" HorizontalAlignment="Center" TextAlignment="Center" Margin="0,12,0,8" FontFamily="Cascadia Mono, Consolas"/>
                  <Border Width="230" Height="48" Background="#0B0C0F" CornerRadius="8" ClipToBounds="True">
                    <Polyline x:Name="GrafCpu" Stroke="#E5B256" StrokeThickness="1.8"/>
                  </Border>
                </StackPanel>
                <StackPanel HorizontalAlignment="Center">
                  <Grid Width="180" Height="180">
                    <Ellipse Stroke="#20242B" StrokeThickness="10"/>
                    <Ellipse Stroke="#23272F" StrokeThickness="1" Margin="20" StrokeDashArray="2 4"/>
                    <Ellipse x:Name="AnelRam" Stroke="#5AA9F0" StrokeThickness="10" StrokeDashCap="Round" StrokeDashArray="53.407 53.407" StrokeDashOffset="53.407" RenderTransformOrigin="0.5,0.5">
                      <Ellipse.RenderTransform><RotateTransform Angle="-90"/></Ellipse.RenderTransform>
                    </Ellipse>
                    <Grid HorizontalAlignment="Center" VerticalAlignment="Center">
                      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                      <TextBlock x:Name="MonRam" Text="-" FontSize="38" FontWeight="Bold" HorizontalAlignment="Center" TextAlignment="Center"/>
                      <TextBlock Grid.Row="1" Text="Memória" Style="{StaticResource Rotulo}" HorizontalAlignment="Center" TextAlignment="Center" Margin="0,-2,0,0"/>
                    </Grid>
                  </Grid>
                  <TextBlock x:Name="MonRamInfo" Text="" Foreground="#8B93A1" FontSize="12.5" HorizontalAlignment="Center" TextAlignment="Center" Margin="0,12,0,8" FontFamily="Cascadia Mono, Consolas"/>
                  <Border Width="230" Height="48" Background="#0B0C0F" CornerRadius="8" ClipToBounds="True">
                    <Polyline x:Name="GrafRam" Stroke="#5AA9F0" StrokeThickness="1.8"/>
                  </Border>
                </StackPanel>
                <StackPanel HorizontalAlignment="Center">
                  <Grid Width="180" Height="180">
                    <Ellipse Stroke="#20242B" StrokeThickness="10"/>
                    <Ellipse Stroke="#23272F" StrokeThickness="1" Margin="20" StrokeDashArray="2 4"/>
                    <Ellipse x:Name="AnelGpu" Stroke="#3DD68C" StrokeThickness="10" StrokeDashCap="Round" StrokeDashArray="53.407 53.407" StrokeDashOffset="53.407" RenderTransformOrigin="0.5,0.5">
                      <Ellipse.RenderTransform><RotateTransform Angle="-90"/></Ellipse.RenderTransform>
                    </Ellipse>
                    <Grid HorizontalAlignment="Center" VerticalAlignment="Center">
                      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                      <TextBlock x:Name="MonGpu" Text="-" FontSize="38" FontWeight="Bold" HorizontalAlignment="Center" TextAlignment="Center"/>
                      <TextBlock Grid.Row="1" Text="Vídeo (GPU)" Style="{StaticResource Rotulo}" HorizontalAlignment="Center" TextAlignment="Center" Margin="0,-2,0,0"/>
                    </Grid>
                  </Grid>
                  <TextBlock x:Name="MonGpuInfo" Text="motor 3D" Foreground="#8B93A1" FontSize="12.5" HorizontalAlignment="Center" TextAlignment="Center" Margin="0,12,0,8" FontFamily="Cascadia Mono, Consolas"/>
                  <Border Width="230" Height="48" Background="#0B0C0F" CornerRadius="8" ClipToBounds="True">
                    <Polyline x:Name="GrafGpu" Stroke="#3DD68C" StrokeThickness="1.8"/>
                  </Border>
                </StackPanel>
              </UniformGrid>
            </Border>
            <UniformGrid Columns="4" Margin="0,0,-14,0">
              <Border Style="{StaticResource Card}" Margin="0,0,14,14" Padding="18,18">
                <StackPanel HorizontalAlignment="Center">
                  <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                    <TextBlock Text="&#xE9CA;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#7D8594" Margin="0,3,7,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                    <TextBlock Text="Temperatura" Style="{StaticResource Rotulo}" VerticalAlignment="Center"/>
                  </StackPanel>
                  <TextBlock x:Name="MonTemp" Text="-" FontSize="30" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,10,0,10"/>
                  <Border Width="150" Height="6" CornerRadius="3" ClipToBounds="True">
                    <Border.Background>
                      <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                        <GradientStop Color="#3DD68C" Offset="0"/><GradientStop Color="#E5B256" Offset="0.6"/><GradientStop Color="#F0616D" Offset="1"/>
                      </LinearGradientBrush>
                    </Border.Background>
                    <Border x:Name="TempTampa" HorizontalAlignment="Right" Width="0" Background="#23272F"/>
                  </Border>
                  <TextBlock x:Name="MonTempInfo" Text="" Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" TextAlignment="Center" Margin="0,9,0,0"/>
                  <Button x:Name="BtnResfriar" Style="{StaticResource BtnOuro}" Content="Resfriar agora" HorizontalAlignment="Center" Margin="0,12,0,0" Padding="16,7"
                          ToolTip="Pausa o Turbo Boost do processador e põe a ventoinha no máximo. Clique de novo para voltar ao normal."/>
                  <TextBlock x:Name="TxtResfriar" Visibility="Collapsed" Text="" Foreground="#3DD68C" FontSize="11.5" TextWrapping="Wrap" TextAlignment="Center" Margin="0,8,0,0"/>
                  <TextBlock x:Name="TxtVentoinha" Text="" Foreground="#6E7684" FontSize="11.5" TextAlignment="Center" Margin="0,6,0,0"/>
                </StackPanel>
              </Border>
              <Border Style="{StaticResource Card}" Margin="0,0,14,14" Padding="18,18">
                <StackPanel HorizontalAlignment="Center">
                  <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                    <TextBlock Text="&#xEDA2;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#7D8594" Margin="0,3,7,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                    <TextBlock Text="Disco" Style="{StaticResource Rotulo}" VerticalAlignment="Center"/>
                  </StackPanel>
                  <TextBlock x:Name="MonDisco" Text="-" FontSize="30" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,10,0,6"/>
                  <TextBlock x:Name="MonDiscoInfo" Text="" Foreground="#8B93A1" FontSize="12" FontFamily="Cascadia Mono, Consolas" TextAlignment="Center" TextWrapping="Wrap"/>
                </StackPanel>
              </Border>
              <Border Style="{StaticResource Card}" Margin="0,0,14,14" Padding="18,18">
                <StackPanel HorizontalAlignment="Center">
                  <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                    <TextBlock Text="&#xE774;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#7D8594" Margin="0,3,7,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                    <TextBlock Text="Rede" Style="{StaticResource Rotulo}" VerticalAlignment="Center"/>
                  </StackPanel>
                  <TextBlock x:Name="MonRede" Text="-" FontSize="24" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,12,0,6"/>
                  <TextBlock x:Name="MonRedeInfo" Text="" Foreground="#8B93A1" FontSize="13" FontFamily="Cascadia Mono, Consolas" HorizontalAlignment="Center"/>
                </StackPanel>
              </Border>
              <Border Style="{StaticResource Card}" Margin="0,0,14,14" Padding="18,18">
                <StackPanel HorizontalAlignment="Center">
                  <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                    <TextBlock Text="&#xE83F;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#7D8594" Margin="0,3,7,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                    <TextBlock Text="Energia" Style="{StaticResource Rotulo}" VerticalAlignment="Center"/>
                  </StackPanel>
                  <TextBlock x:Name="MonEnergia" Text="-" FontSize="30" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,10,0,10"/>
                  <Grid Width="150" Height="14" HorizontalAlignment="Center">
                    <Border BorderBrush="#3A404C" BorderThickness="1.5" CornerRadius="4" Margin="0,0,5,0">
                      <Grid Margin="2">
                        <Border Background="#20242B" CornerRadius="2"/>
                        <Border x:Name="BatNivel" HorizontalAlignment="Left" Width="0" CornerRadius="2" Background="#3DD68C"/>
                      </Grid>
                    </Border>
                    <Border Width="3" Height="6" HorizontalAlignment="Right" CornerRadius="1" Background="#3A404C"/>
                  </Grid>
                  <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,9,0,0">
                    <TextBlock x:Name="BatRaio" Text="&#xE945;" FontFamily="{StaticResource Icones}" FontSize="11" Foreground="#E5B256" Margin="0,3,5,0" Visibility="Collapsed" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                    <TextBlock x:Name="MonEnergiaInfo" Text="" Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" TextAlignment="Center" MaxWidth="160" VerticalAlignment="Center"/>
                  </StackPanel>
                </StackPanel>
              </Border>
            </UniformGrid>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Quem está usando mais processador agora" Style="{StaticResource Secao}" Margin="0,0,0,12"/>
                <TextBlock x:Name="TxtConsumoApp" Text="" Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,0,0,10"/>
                <StackPanel x:Name="MonProcs"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== OTIMIZAÇÕES ========== -->
          <StackPanel x:Name="PagTweaks" Visibility="Collapsed">
            <TextBlock Text="Otimizações" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Cada chave liga ou desliga na hora. O selo mostra o ganho real esperado, sem exagero. &quot;Duvidoso&quot; quer dizer que a internet vende como milagre, mas não há prova." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                  <Button x:Name="BtnTwRec" Style="{StaticResource BtnOuro}" Content="Aplicar recomendados"/>
                  <Button x:Name="BtnTwUndo" Style="{StaticResource Btn}" Content="Desfazer todos" Margin="0"/>
                </StackPanel>
                <StackPanel VerticalAlignment="Center">
                  <TextBlock x:Name="TxtTwScore" Text="" FontSize="18" FontWeight="SemiBold"/>
                  <TextBlock Text="Recomendados ativos" Foreground="#8B93A1" FontSize="12.5"/>
                </StackPanel>
              </DockPanel>
            </Border>
            <Border Style="{StaticResource Card}" BorderBrush="#4A4232" Padding="20,16">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="Auto"/>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <Border Width="42" Height="42" CornerRadius="21" Background="{StaticResource Ouro}" VerticalAlignment="Top">
                  <TextBlock Text="&#xE99A;" FontFamily="{StaticResource Icones}" FontSize="20" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                </Border>
                <StackPanel Grid.Column="1" Margin="16,0,16,0">
                  <TextBlock Text="Cloud IA" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                  <TextBlock x:Name="TwIaTexto" Text="Analisando o seu uso..." FontSize="13.5" TextWrapping="Wrap" Margin="0,4,0,10" LineHeight="20"/>
                  <WrapPanel>
                    <RadioButton x:Name="TwFiltroTodos" Style="{StaticResource Pilula}" GroupName="TwFiltro" Tag="todos" Content="Todas" IsChecked="True"/>
                    <RadioButton x:Name="TwFiltroRec" Style="{StaticResource Pilula}" GroupName="TwFiltro" Tag="rec" Content="Recomendo"/>
                    <RadioButton x:Name="TwFiltroOpc" Style="{StaticResource Pilula}" GroupName="TwFiltro" Tag="opc" Content="Opcionais"/>
                    <RadioButton x:Name="TwFiltroEvitar" Style="{StaticResource Pilula}" GroupName="TwFiltro" Tag="evitar" Content="Melhor não mexer"/>
                    <RadioButton x:Name="TwFiltroGamer" Style="{StaticResource Pilula}" GroupName="TwFiltro" Tag="gamer" Content="Gamer e input lag"/>
                    <RadioButton x:Name="TwFiltroLigadas" Style="{StaticResource Pilula}" GroupName="TwFiltro" Tag="ligadas" Content="Ligadas"/>
                  </WrapPanel>
                  <Grid Margin="0,10,0,0" MaxWidth="520" HorizontalAlignment="Left">
                    <TextBox x:Name="TwBusca" Padding="34,8,12,8" FontSize="13.5"/>
                    <TextBlock Text="&#xE721;" FontFamily="{StaticResource Icones}" FontSize="14" Foreground="#7D8594" VerticalAlignment="Center" Margin="12,0,0,0" IsHitTestVisible="False" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                    <TextBlock x:Name="TwBuscaDica" Text="Buscar: o que você quer resolver? (ex.: jogo travando, mouse, privacidade)" Foreground="#6E7684" FontSize="13" VerticalAlignment="Center" Margin="36,0,12,0" IsHitTestVisible="False" TextTrimming="CharacterEllipsis"/>
                  </Grid>
                </StackPanel>
                <Button x:Name="BtnTwIa" Grid.Column="2" Style="{StaticResource BtnOuro}" Content="Aplicar o que eu recomendo" VerticalAlignment="Top"/>
              </Grid>
            </Border>
            <StackPanel x:Name="TweaksPanel"/>
          </StackPanel>

          <!-- ========== INICIALIZAÇÃO ========== -->
          <StackPanel x:Name="PagStartup" Visibility="Collapsed">
            <TextBlock Text="Inicialização" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Escolha o que abre junto com o Windows. Desligar aqui não desinstala nada: é o mesmo mecanismo do Gerenciador de Tarefas." Style="{StaticResource Sub}"/>
            <Border x:Name="IaStartupCard" Style="{StaticResource Card}" BorderBrush="#4A4232" Visibility="Collapsed">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="Auto"/>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <Border Width="42" Height="42" CornerRadius="21" Background="{StaticResource Ouro}" VerticalAlignment="Top">
                  <TextBlock Text="&#xE99A;" FontFamily="{StaticResource Icones}" FontSize="20" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                </Border>
                <StackPanel Grid.Column="1" Margin="16,0,16,0">
                  <TextBlock Text="Cloud IA" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                  <TextBlock x:Name="IaStartupTexto" Text="" FontSize="13.5" TextWrapping="Wrap" Margin="0,4,0,0" LineHeight="20"/>
                </StackPanel>
                <Button x:Name="BtnIaStartup" Grid.Column="2" Style="{StaticResource BtnOuro}" Content="Desligar sugeridos" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel Margin="0,0,0,12">
                  <Button x:Name="BtnStartupRefresh" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Atualizar lista" Margin="0"/>
                  <TextBlock x:Name="TxtStartupInfo" Text="" Foreground="#8B93A1" VerticalAlignment="Center"/>
                </DockPanel>
                <StackPanel x:Name="StartupPanel"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== DEBLOAT ========== -->
          <StackPanel x:Name="PagBloat" Visibility="Collapsed">
            <TextBlock Text="Apps desnecessários" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Também chamado de &quot;debloat&quot;: tira os apps que já vêm de fábrica no Windows e que quase ninguém usa (jogos de propaganda, notícias, Xbox, Cortana etc.). Eles ocupam espaço e alguns rodam escondidos. Só aparecem os que estão no seu PC. &quot;Marcar só os essenciais&quot; escolhe os que podem sair sem medo. Se sentir falta de algum, é só baixar de novo na Microsoft Store." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <WrapPanel Margin="0,0,0,12">
                  <Button x:Name="BtnBloatEssencial" Style="{StaticResource Btn}" Content="Marcar só os essenciais"/>
                  <Button x:Name="BtnBloatNenhum" Style="{StaticResource Btn}" Content="Desmarcar tudo"/>
                  <Button x:Name="BtnBloatRemover" Style="{StaticResource BtnOuro}" Content="Remover selecionados"/>
                </WrapPanel>
                <CheckBox x:Name="ChkBloatProv" Style="{StaticResource Marca}" Content="Também impedir que voltem quando criar outra conta de usuário" IsChecked="True"/>
                <StackPanel x:Name="BloatPanel" Margin="0,10,0,0"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== PRIORIDADE ========== -->
          <StackPanel x:Name="PagPrio" Visibility="Collapsed">
            <TextBlock Text="Prioridade de programas" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Quando o processador está ocupado, o Windows decide quem vai primeiro na fila. Aqui você coloca os seus programas importantes na frente. Fica gravado no Windows: vale sempre que o programa abrir, mesmo com o Cloud Boost fechado." Style="{StaticResource Sub}"/>
            <Border x:Name="PrioIaCard" Style="{StaticResource Card}" BorderBrush="#4A4232" Visibility="Collapsed">
              <StackPanel>
                <StackPanel Orientation="Horizontal">
                  <Border Width="34" Height="34" CornerRadius="17" Background="{StaticResource Ouro}" Margin="0,0,12,0">
                    <TextBlock Text="&#xE99A;" FontFamily="{StaticResource Icones}" FontSize="16" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                  </Border>
                  <StackPanel VerticalAlignment="Center">
                    <TextBlock Text="Cloud IA" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                    <TextBlock Text="Programas do seu PC que ganham com prioridade" FontSize="14.5" FontWeight="SemiBold"/>
                  </StackPanel>
                </StackPanel>
                <StackPanel x:Name="PrioIaLista" Margin="0,12,0,0"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Escolha o nível" Style="{StaticResource Secao}" Margin="0,0,0,12"/>
                <UniformGrid Columns="3" Margin="0,0,-12,16">
                  <RadioButton x:Name="PrioAlta" Style="{StaticResource Modo}" GroupName="Prio">
                    <StackPanel>
                      <TextBlock Text="&#xE945;" FontFamily="{StaticResource Icones}" FontSize="20" Foreground="#F0616D" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                      <TextBlock Text="Alta (máxima)" FontSize="14.5" FontWeight="SemiBold" Margin="0,8,0,3"/>
                      <TextBlock Text="Fura a fila. Para a DAW ao vivo ou um jogo pesado. Se o programa travar, o PC fica lento até fechar ele." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                    </StackPanel>
                  </RadioButton>
                  <RadioButton x:Name="PrioAcima" Style="{StaticResource Modo}" GroupName="Prio" IsChecked="True">
                    <StackPanel>
                      <TextBlock Text="&#xE74A;" FontFamily="{StaticResource Icones}" FontSize="20" Foreground="#E5B256" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                      <TextBlock Text="Acima do normal" FontSize="14.5" FontWeight="SemiBold" Margin="0,8,0,3"/>
                      <TextBlock Text="Passa na frente dos programas comuns sem atrapalhar o resto. Seguro para qualquer programa." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                    </StackPanel>
                  </RadioButton>
                  <RadioButton x:Name="PrioAbaixo" Style="{StaticResource Modo}" GroupName="Prio">
                    <StackPanel>
                      <TextBlock Text="&#xE74B;" FontFamily="{StaticResource Icones}" FontSize="20" Foreground="#5AA9F0" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                      <TextBlock Text="Abaixo do normal" FontSize="14.5" FontWeight="SemiBold" Margin="0,8,0,3"/>
                      <TextBlock Text="Cede a vez. Para coisas de fundo que atrapalham: sincronizadores, torrent, atualizadores." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                    </StackPanel>
                  </RadioButton>
                </UniformGrid>
                <Button x:Name="BtnPrioAdd" Style="{StaticResource BtnOuro}" Content="Escolher programa (.exe)" HorizontalAlignment="Left"/>
                <TextBlock Text="Não existe opção &quot;Tempo real&quot; de propósito: ela pode travar até o mouse e o teclado." Foreground="#6E7684" FontSize="12" TextWrapping="Wrap" Margin="0,12,0,0"/>
              </StackPanel>
            </Border>
            <TextBlock Text="Com prioridade definida" Style="{StaticResource Rotulo}" Margin="2,4,0,10"/>
            <Border Style="{StaticResource Card}">
              <StackPanel x:Name="PrioPanel"/>
            </Border>
          </StackPanel>

          <!-- ========== LIMPEZA ========== -->
          <StackPanel x:Name="PagLimpeza" Visibility="Collapsed">
            <TextBlock Text="Limpeza" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Mostra quanto cada item ocupa antes de apagar. Arquivos em uso são pulados automaticamente." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel Margin="0,0,0,8">
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="BtnLimpScan" Style="{StaticResource Btn}" Content="Calcular de novo"/>
                    <Button x:Name="BtnLimpRun" Style="{StaticResource BtnOuro}" Content="Limpar selecionados" Margin="0"/>
                  </StackPanel>
                  <StackPanel Orientation="Horizontal">
                    <Border Width="64" Height="64" CornerRadius="16" Background="#20242B" Margin="0,0,18,0" VerticalAlignment="Center">
                      <Canvas x:Name="Lixeira" Width="64" Height="64" ClipToBounds="True">
                        <Canvas x:Name="LixoTampa" Width="64" Height="64">
                          <Canvas.RenderTransform><RotateTransform x:Name="LixoGiro" CenterX="32" CenterY="9" Angle="-14"/></Canvas.RenderTransform>
                          <Path Data="M32,9 L32,33" Stroke="#D9A441" StrokeThickness="3.2" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                          <Path Data="M25.5,32 L38.5,32 L38.5,37 L25.5,37 Z" Fill="#D9A441" StrokeLineJoin="Round"/>
                          <Path Data="M25,38 L39,38 L45,53 Q32,56 19,53 Z" Fill="#D9A441" Stroke="#D9A441" StrokeThickness="1" StrokeLineJoin="Round" Opacity="0.92"/>
                          <Path Data="M28,41 L26,51 M32,41 L32,52 M36,41 L38,51" Stroke="#20242B" StrokeThickness="1.4" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Opacity="0.55"/>
                        </Canvas>
                        <Canvas x:Name="LixoCaindo" Width="64" Height="64" Panel.ZIndex="5"/>
                        <Border x:Name="LixoOk" Canvas.Left="17" Canvas.Top="17" Width="30" Height="30" CornerRadius="15" Background="#3DD68C" Opacity="0" RenderTransformOrigin="0.5,0.5" Panel.ZIndex="6">
                          <Border.RenderTransform><ScaleTransform x:Name="LixoOkEscala" ScaleX="0.3" ScaleY="0.3"/></Border.RenderTransform>
                          <TextBlock Text="&#xE73E;" FontFamily="{StaticResource Icones}" FontSize="15" Foreground="#0E1013" HorizontalAlignment="Center" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                        </Border>
                      </Canvas>
                    </Border>
                    <StackPanel VerticalAlignment="Center">
                      <TextBlock x:Name="TxtLimpTotal" Text="..." FontSize="28" FontWeight="Bold"/>
                      <TextBlock x:Name="TxtLimpSub" Text="podem ser liberados (itens marcados)" Foreground="#8B93A1" FontSize="12.5"/>
                    </StackPanel>
                  </StackPanel>
                </DockPanel>
                <StackPanel x:Name="LimpezaPanel"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== MANUTENÇÃO ========== -->
          <StackPanel x:Name="PagManut" Visibility="Collapsed">
            <TextBlock Text="Manutenção" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Reparos nativos do Windows. Rodam aqui dentro, com o progresso embaixo da tela, e você pode continuar usando o PC." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <CheckBox x:Name="ChkSemanal" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Revisão semanal automática" Style="{StaticResource Secao}"/>
                    <TextBlock Text="Uma vez por semana o Windows confere e repara os arquivos do sistema, limpa os temporários e otimiza o disco, sozinho. Só começa com o PC parado há 10 minutos, nunca no meio do uso." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Border Margin="0,14,0,0" Padding="14,11" CornerRadius="12" Background="#1E1B14">
                  <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                    <TextBlock Text="&#xE99A;" FontFamily="{StaticResource Icones}" FontSize="15" Foreground="#E5B256" Margin="0,1,10,0" VerticalAlignment="Top" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                    <TextBlock x:Name="SemanalIa" Grid.Column="1" Text="" Foreground="#E5B256" FontSize="12.5" TextWrapping="Wrap" LineHeight="18"/>
                  </Grid>
                </Border>
                <TextBlock Text="Dia" Style="{StaticResource Rotulo}" Margin="0,14,0,8"/>
                <WrapPanel x:Name="SemanalDias"/>
                <TextBlock Text="Horário" Style="{StaticResource Rotulo}" Margin="0,12,0,8"/>
                <WrapPanel x:Name="SemanalHoras"/>
                <TextBlock x:Name="SemanalUltima" Text="" Foreground="#8B93A1" FontSize="12.5" Margin="0,12,0,0"/>
              </StackPanel>
            </Border>
            <WrapPanel x:Name="ManutPanel" Margin="0,0,-14,0"/>
          </StackPanel>

          <!-- ========== INSTALAR ========== -->
          <!-- ========== DRIVERS ========== -->
          <StackPanel x:Name="PagIA" Visibility="Collapsed">
            <TextBlock Text="Assistente" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Pergunte sobre o seu PC. O assistente roda aqui dentro, sem internet e sem custo, e responde com as peças, os testes e o Raio-X deste computador." Style="{StaticResource Sub}"/>
            <Border x:Name="IaChaveCard" Style="{StaticResource Card}" BorderBrush="#4A4232" Background="#1E1B14" Visibility="Collapsed">
              <StackPanel>
                <TextBlock Text="Ligar a Cloud IA" Style="{StaticResource Secao}"/>
                <TextBlock Text="A conversa usa a inteligência artificial do Claude, da Anthropic, que cobra por uso (centavos por pergunta). Crie uma chave em console.anthropic.com > API Keys, cole aqui e pronto. A chave fica guardada protegida pelo Windows, só nesta conta." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,12"/>
                <DockPanel>
                  <Button x:Name="BtnIaSite" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Criar chave" Margin="10,0,0,0"/>
                  <Button x:Name="BtnIaChave" DockPanel.Dock="Right" Style="{StaticResource BtnOuro}" Content="Salvar chave" Margin="10,0,0,0"/>
                  <PasswordBox x:Name="TxtIaChave" Height="38" Padding="10,8" Background="#101217" Foreground="#ECEEF2" BorderBrush="#2E333D" CaretBrush="#D9A441" VerticalContentAlignment="Center"/>
                </DockPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}" Padding="22,20">
              <StackPanel>
                <StackPanel x:Name="IaConversa"/>
                <WrapPanel x:Name="IaSugestoes" Margin="0,4,0,14"/>
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <TextBox x:Name="TxtIaPergunta" AcceptsReturn="False" TextWrapping="Wrap" MaxHeight="120" VerticalScrollBarVisibility="Auto" Padding="14,11"/>
                  <TextBlock x:Name="IaDica" Text="Escreva sua pergunta e aperte Enter..." Foreground="#6E7684" Margin="16,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
                  <Button x:Name="BtnIaEnviar" Grid.Column="1" Style="{StaticResource BtnOuro}" Content="Perguntar" Margin="10,0,0,0"/>
                </Grid>
                <DockPanel Margin="0,10,0,0">
                  <Button x:Name="BtnIaLimpar" DockPanel.Dock="Right" Style="{StaticResource BtnLink}" Content="Nova conversa"/>
                  <TextBlock x:Name="TxtIaStatus" Text="" Foreground="#6E7684" FontSize="11.5" VerticalAlignment="Center"/>
                </DockPanel>
              </StackPanel>
            </Border>
          </StackPanel>

          <StackPanel x:Name="PagRaioX" Visibility="Collapsed">
            <TextBlock Text="Raio-X do PC" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Mede o computador por uns 30 segundos e mostra o que está deixando ele lento, do mais grave para o menos grave. Onde for seguro, dá para corrigir com um clique." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}" BorderBrush="#4A4232" Background="#1E1B14">
              <StackPanel>
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <Grid Width="88" Height="88" VerticalAlignment="Center" Margin="0,0,8,0">
                    <Ellipse x:Name="RxAnel" Width="64" Height="64" Stroke="{DynamicResource Ouro}" StrokeThickness="2" Opacity="0" RenderTransformOrigin="0.5,0.5">
                      <Ellipse.RenderTransform><ScaleTransform/></Ellipse.RenderTransform>
                    </Ellipse>
                    <Border Width="64" Height="64" CornerRadius="32" Background="#2E2716">
                      <Border.Clip><EllipseGeometry Center="32,32" RadiusX="32" RadiusY="32"/></Border.Clip>
                      <Grid>
                        <TextBlock x:Name="RxIcone" Text="&#xE7F4;" FontFamily="{StaticResource Icones}" FontSize="28" Foreground="#E5B256" HorizontalAlignment="Center" VerticalAlignment="Center" Opacity="0" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                        <Rectangle x:Name="RxLaser" Height="3" VerticalAlignment="Top" Opacity="0">
                          <Rectangle.Fill><SolidColorBrush Color="#E5B256"/></Rectangle.Fill>
                          <Rectangle.OpacityMask>
                            <LinearGradientBrush StartPoint="0,0.5" EndPoint="1,0.5">
                              <GradientStop Color="#00000000" Offset="0"/><GradientStop Color="#FF000000" Offset="0.5"/><GradientStop Color="#00000000" Offset="1"/>
                            </LinearGradientBrush>
                          </Rectangle.OpacityMask>
                          <Rectangle.Effect><DropShadowEffect BlurRadius="10" ShadowDepth="0" Color="#E5B256" Opacity="1"/></Rectangle.Effect>
                          <Rectangle.RenderTransform><TranslateTransform/></Rectangle.RenderTransform>
                        </Rectangle>
                        <TextBlock x:Name="RxNota" Text="?" FontSize="24" FontWeight="Bold" Foreground="#E5B256" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                      </Grid>
                    </Border>
                  </Grid>
                  <StackPanel Grid.Column="1" VerticalAlignment="Center">
                    <TextBlock Text="Cloud IA" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                    <TextBlock x:Name="RxTitulo" Text="Pronto para examinar o seu PC" FontSize="16" FontWeight="SemiBold" Margin="0,3,0,0"/>
                    <TextBlock x:Name="RxResumo" Text="Deixe os programas que você usa abertos, como no dia a dia, para a medição ser real." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,3,0,0"/>
                  </StackPanel>
                  <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" Margin="16,0,0,0">
                    <Button x:Name="BtnRxRelatorio" Style="{StaticResource Btn}" Margin="0,0,8,0" ToolTip="Gera um arquivo de texto na Área de Trabalho com tudo o que o suporte precisa ver.">
                      <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE9F9;" FontFamily="{StaticResource Icones}" Margin="0,3,8,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/><TextBlock Text="Relatório" VerticalAlignment="Center"/></StackPanel>
                    </Button>
                    <Button x:Name="BtnRxPowerShell" Style="{StaticResource Btn}" Margin="0,0,8,0" ToolTip="Abre o PowerShell como administrador, para quando o suporte pedir um comando.">
                      <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE756;" FontFamily="{StaticResource Icones}" Margin="0,3,8,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/><TextBlock Text="PowerShell" VerticalAlignment="Center"/></StackPanel>
                    </Button>
                    <Button x:Name="BtnRaioX" Style="{StaticResource BtnOuro}" Content="Fazer o Raio-X"/>
                  </StackPanel>
                </Grid>
                <Grid x:Name="RxBarraLinha" Visibility="Collapsed" Margin="82,14,0,0">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <ProgressBar x:Name="RxBarra" Style="{StaticResource Barra}" Height="6" Maximum="100" VerticalAlignment="Center" Foreground="{DynamicResource Ouro}"/>
                  <TextBlock x:Name="RxFase" Grid.Column="1" Text="" Width="210" TextAlignment="Right" FontSize="12" Foreground="#8B93A1" VerticalAlignment="Center"/>
                </Grid>
              </StackPanel>
            </Border>
            <StackPanel x:Name="RxLista"/>
            <Border Style="{StaticResource Card}" Margin="0,4,0,0">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnEnergia" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Analisar energia" VerticalAlignment="Center" Margin="16,0,0,0"/>
                  <StackPanel>
                    <TextBlock Text="Energia e carregador" Style="{StaticResource Secao}"/>
                    <TextBlock Text="O notebook fica trocando entre tomada e bateria? Aqui dá para ver se é mau contato no cabo ou na entrada, o carregador se desligando por calor ou excesso de carga, ou a bateria gasta. Usa o histórico que o próprio Windows guarda dos últimos 7 dias." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <TextBlock x:Name="TxtEnergiaStatus" Text="" Foreground="#8B93A1" FontSize="12" Margin="0,12,0,0" Visibility="Collapsed"/>
                <UniformGrid x:Name="EnergiaGrade" Columns="4" Margin="0,14,0,0" Visibility="Collapsed"/>
                <StackPanel x:Name="EnergiaLista" Margin="0,6,0,0"/>
                <Border x:Name="EnergiaVeredito" CornerRadius="10" Padding="16,14" Margin="0,10,0,0" Background="#20242B" Visibility="Collapsed">
                  <TextBlock x:Name="TxtEnergiaVeredito" Text="" FontSize="13.5" TextWrapping="Wrap" LineHeight="20"/>
                </Border>
              </StackPanel>
            </Border>
          </StackPanel>

          <StackPanel x:Name="PagDrivers" Visibility="Collapsed">
            <TextBlock Text="Drivers" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Confere os drivers do seu PC e instala as atualizações oficiais pelo Windows Update: o mesmo canal que a Microsoft e os fabricantes (Intel, Realtek, AMD, NVIDIA...) usam. Nada de site desconhecido. Antes de instalar, cria um ponto de restauração." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}" BorderBrush="#4A4232" Background="#1E1B14">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <Border Width="44" Height="44" CornerRadius="22" Background="{StaticResource Ouro}" VerticalAlignment="Top" Margin="0,0,16,0">
                  <TextBlock x:Name="DrvIaIcone" Text="&#xE964;" FontFamily="{StaticResource Icones}" FontSize="19" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center" RenderTransformOrigin="0.5,0.5">
                    <TextBlock.RenderTransform><RotateTransform Angle="0"/></TextBlock.RenderTransform>
                  </TextBlock>
                </Border>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                  <TextBlock Text="Cloud IA" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                  <TextBlock x:Name="TxtDrvIa" Text="Lendo os drivers do seu PC..." FontSize="13.5" TextWrapping="Wrap" Margin="0,3,0,0"/>
                </StackPanel>
                <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" Margin="16,0,0,0">
                  <Button x:Name="BtnDrvBuscar" Style="{StaticResource Btn}" Content="Procurar atualizações"/>
                  <Button x:Name="BtnDrvInstalar" Style="{StaticResource BtnOuro}" Content="Atualizar todos" Margin="0" Visibility="Collapsed"/>
                </StackPanel>
              </Grid>
            </Border>
            <Border x:Name="DrvAtualCard" Style="{StaticResource Card}" Visibility="Collapsed">
              <StackPanel>
                <TextBlock Text="Atualizações oficiais disponíveis" Style="{StaticResource Secao}" Margin="0,0,0,10"/>
                <StackPanel x:Name="DrvAtualizacoes"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <CheckBox x:Name="ChkDrvSemanal" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                <StackPanel Margin="0,0,16,0">
                  <TextBlock Text="Atualizar drivers sozinho toda semana" Style="{StaticResource Secao}"/>
                  <TextBlock Text="Junto com a revisão semanal (com o PC parado), procura atualizações oficiais de drivers e instala, com um ponto de restauração antes. Se algum driver der problema, dá para voltar." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  <TextBlock x:Name="TxtDrvUltima" Text="" Foreground="#6E7684" FontSize="12" Margin="0,6,0,0"/>
                </StackPanel>
              </DockPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel Margin="0,0,0,10">
                  <Button x:Name="BtnDrvGerenciador" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Gerenciador de Dispositivos" Margin="0"/>
                  <TextBlock Text="Saúde dos dispositivos" Style="{StaticResource Secao}" VerticalAlignment="Center"/>
                </DockPanel>
                <StackPanel x:Name="DrvSaude"><TextBlock Text="Conferindo..." Foreground="#8B93A1" FontSize="12.5"/></StackPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel Margin="0,0,0,10">
                  <Button x:Name="BtnDrvSite" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Site do fabricante" Margin="0" Visibility="Collapsed"/>
                  <TextBlock Text="Seus drivers principais" Style="{StaticResource Secao}" VerticalAlignment="Center"/>
                </DockPanel>
                <StackPanel x:Name="DrvLista"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <StackPanel x:Name="PagPlugins" Visibility="Collapsed">
            <TextBlock Text="Plugins" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Programas extras que se ligam ao Cloud Boost. Cada um fica na pasta de plugins, só é baixado se você instalar e não roda sozinho em segundo plano: o Cloud Boost continua leve." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                  <Button x:Name="BtnPlugAtu" Style="{StaticResource Btn}" Content="Procurar novos" Margin="0,0,8,0"/>
                  <Button x:Name="BtnPlugPasta" Style="{StaticResource Btn}" Content="Abrir a pasta de plugins"/>
                </StackPanel>
                <TextBlock x:Name="TxtPlugResumo" Text="Carregando a lista de plugins..." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" VerticalAlignment="Center" Margin="0,0,16,0"/>
              </DockPanel>
            </Border>
            <StackPanel x:Name="PlugLista"/>
          </StackPanel>

          <StackPanel x:Name="PagReparo" Visibility="Collapsed">
            <TextBlock Text="Reparo do Windows" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Jogo ou programa reclamando que falta um arquivo? Tudo aqui vem direto da Microsoft, pelo instalador oficial do Windows. Nunca baixe DLL avulsa de site: é um jeito comum de pegar vírus." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Falta um arquivo .dll?" Style="{StaticResource Secao}"/>
                <TextBlock Text="Digite o nome que apareceu no erro. O Cloud Boost descobre de qual pacote oficial ele faz parte e instala." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,12"/>
                <DockPanel>
                  <Button x:Name="BtnDll" DockPanel.Dock="Right" Style="{StaticResource BtnOuro}" Content="Resolver" Margin="10,0,0,0"/>
                  <TextBox x:Name="TxtDll" Padding="12,8,12,8" FontSize="13.5" VerticalContentAlignment="Center" ToolTip="Exemplos: MSVCP140.dll, VCRUNTIME140_1.dll, d3dx9_43.dll, XINPUT1_3.dll, MSVCR100.dll"/>
                </DockPanel>
                <TextBlock x:Name="TxtDllRes" Text="" FontSize="13" TextWrapping="Wrap" Margin="0,10,0,0" Visibility="Collapsed"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnRepTudo" DockPanel.Dock="Right" Style="{StaticResource BtnOuro}" Content="Instalar tudo que falta" VerticalAlignment="Center" Margin="16,0,0,0" Visibility="Collapsed"/>
                  <StackPanel>
                    <TextBlock Text="Pacotes que jogos e programas precisam" Style="{StaticResource Secao}"/>
                    <TextBlock x:Name="TxtRepResumo" Text="Conferindo o que está instalado..." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Grid x:Name="RepBarraLinha" Visibility="Collapsed" Margin="0,14,0,0">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <ProgressBar x:Name="RepBarra" Style="{StaticResource Barra}" Height="6" Maximum="100" VerticalAlignment="Center" Foreground="{DynamicResource Ouro}"/>
                  <TextBlock x:Name="RepFase" Grid.Column="1" Text="" MinWidth="220" TextAlignment="Right" FontSize="12" Foreground="#8B93A1" VerticalAlignment="Center" Margin="12,0,0,0"/>
                </Grid>
                <StackPanel x:Name="RepLista" Margin="0,8,0,0"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <Button x:Name="BtnRepManut" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Abrir a Manutenção" VerticalAlignment="Center" Margin="16,0,0,0"/>
                <StackPanel>
                  <TextBlock Text="Arquivos do próprio Windows corrompidos" Style="{StaticResource Secao}"/>
                  <TextBlock Text="Se o erro é de um arquivo do Windows (e não de um jogo ou programa), o reparo oficial confere todos e baixa os originais da Microsoft. Fica na Manutenção: Reparar o Windows (DISM e SFC)." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                </StackPanel>
              </DockPanel>
            </Border>
          </StackPanel>

          <StackPanel x:Name="PagInstalar" Visibility="Collapsed">
            <TextBlock Text="Instalar programas" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Clique nos programas para marcar e instale tudo de uma vez, direto pelos instaladores oficiais. Os que você já tem aparecem como instalados." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="BtnInstEss" Style="{StaticResource Btn}" Content="Marcar essenciais"/>
                    <Button x:Name="BtnInstNenhum" Style="{StaticResource Btn}" Content="Limpar seleção"/>
                    <Button x:Name="BtnInstSel" Style="{StaticResource BtnOuro}" Content="Instalar selecionados" Margin="0"/>
                  </StackPanel>
                  <Grid Width="280" HorizontalAlignment="Left">
                    <TextBox x:Name="TxtBusca" Padding="34,8,10,8"/>
                    <TextBlock Text="&#xE721;" FontFamily="{StaticResource Icones}" Foreground="#6E7684" Margin="12,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                    <TextBlock x:Name="BuscaDica" Text="Procurar programa..." Foreground="#6E7684" Margin="36,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
                  </Grid>
                </DockPanel>
                <Border x:Name="InstProgresso" Visibility="Collapsed" Margin="0,16,0,0" Padding="16,14" CornerRadius="12" Background="#1E1B14" BorderBrush="#4A4232" BorderThickness="1">
                  <StackPanel>
                    <DockPanel>
                      <TextBlock x:Name="TxtInstConta" DockPanel.Dock="Right" Text="" Foreground="#E5B256" FontWeight="SemiBold"/>
                      <TextBlock x:Name="TxtInstAtual" Text="" FontWeight="SemiBold"/>
                    </DockPanel>
                    <ProgressBar x:Name="BarInst" Style="{StaticResource Barra}" Margin="0,10,0,0" Maximum="100"/>
                  </StackPanel>
                </Border>
                <TextBlock x:Name="TxtWinget" Text="" Foreground="#F0616D" FontSize="12.5" TextWrapping="Wrap" Margin="0,10,0,0"/>
                <StackPanel x:Name="CatalogoPanel"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <Button x:Name="BtnInstUpgrade" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Atualizar tudo" Margin="0" VerticalAlignment="Center"/>
                <StackPanel Margin="0,0,16,0">
                  <TextBlock Text="Atualizar todos os programas" Style="{StaticResource Secao}"/>
                  <TextBlock Text="Procura versões novas de tudo o que está instalado e atualiza em segundo plano." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                </StackPanel>
              </DockPanel>
            </Border>
          </StackPanel>

          <!-- ========== REDE ========== -->
          <StackPanel x:Name="PagRede" Visibility="Collapsed">
            <TextBlock Text="Rede e ping" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Descubra se o problema é a internet, o Wi-Fi ou o PC." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center" Margin="16,0,0,0">
                    <Button x:Name="BtnAcelerar" Style="{StaticResource Btn}" Content="Verificar" Margin="0,0,8,0"/>
                    <Button x:Name="BtnOtimRede" Style="{StaticResource BtnOuro}" Content="Otimizar conexão"/>
                  </StackPanel>
                  <StackPanel>
                    <TextBlock Text="Acelerar a internet" Style="{StaticResource Secao}"/>
                    <TextBlock Text="Nenhum programa aumenta a velocidade do seu plano. O que dá para fazer é tirar o que segura a internet aqui dentro: VPN, Wi-Fi fraco, algo baixando por trás e ajustes do Windows. Diga a velocidade do seu plano para comparar." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <StackPanel Orientation="Horizontal" Margin="0,14,0,0">
                  <TextBlock Text="Meu plano:" Foreground="#8B93A1" FontSize="12.5" VerticalAlignment="Center" Margin="0,0,10,0"/>
                  <TextBox x:Name="TxtPlano" Width="90" ToolTip="Velocidade de download do plano contratado, em Mbps (está no contrato ou no app da operadora)."/>
                  <TextBlock Text="Mbps" Foreground="#8B93A1" FontSize="12.5" VerticalAlignment="Center" Margin="8,0,0,0"/>
                </StackPanel>
                <DockPanel x:Name="OtimRedeLinha" Margin="0,12,0,0" Visibility="Collapsed">
                  <Button x:Name="BtnDesfazerRede" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Desfazer" VerticalAlignment="Top" Margin="16,0,0,0"/>
                  <TextBlock x:Name="TxtOtimRede" Text="" FontSize="13" TextWrapping="Wrap" LineHeight="20"/>
                </DockPanel>
                <TextBlock x:Name="TxtAcelStatus" Text="" Foreground="#8B93A1" FontSize="12" Margin="0,12,0,0" Visibility="Collapsed"/>
                <StackPanel x:Name="AcelLista" Margin="0,8,0,0"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}" BorderBrush="#4A4232" Background="#1E1B14">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnRedeDiag" DockPanel.Dock="Right" Style="{StaticResource BtnOuro}" Content="Diagnosticar a conexão" VerticalAlignment="Center" Margin="16,0,0,0"/>
                  <StackPanel>
                    <TextBlock Text="Diagnóstico completo" Style="{StaticResource Secao}"/>
                    <TextBlock x:Name="TxtRedeDiag" Text="Testa por partes, do PC até a internet: sinal do Wi-Fi, roteador, internet, DNS e VPN. Assim dá para saber onde está o problema. Leva uns 20 segundos." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Grid x:Name="RedeDiagBarraLinha" Visibility="Collapsed" Margin="0,14,0,0">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <ProgressBar x:Name="RedeDiagBarra" Style="{StaticResource Barra}" Height="6" Maximum="100" VerticalAlignment="Center" Foreground="{DynamicResource Ouro}"/>
                  <TextBlock x:Name="RedeDiagFase" Grid.Column="1" Text="" MinWidth="200" TextAlignment="Right" FontSize="12" Foreground="#8B93A1" VerticalAlignment="Center" Margin="12,0,0,0"/>
                </Grid>
                <UniformGrid x:Name="RedeDiagGrade" Columns="4" Margin="0,14,0,0" Visibility="Collapsed"/>
                <Border x:Name="RedeDiagVeredito" CornerRadius="10" Padding="14,12" Margin="0,4,0,0" Background="#20242B" Visibility="Collapsed">
                  <TextBlock x:Name="TxtRedeVeredito" Text="" FontSize="13.5" TextWrapping="Wrap" TextAlignment="Center"/>
                </Border>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnPing" DockPanel.Dock="Right" Style="{StaticResource BtnOuro}" Content="Iniciar teste" VerticalAlignment="Center" Margin="16,0,0,0"/>
                  <StackPanel>
                    <TextBlock Text="Perda de pacotes" Style="{StaticResource Secao}"/>
                    <TextBlock Text="Manda pacotes pequenos no ritmo de um jogo online (15 por segundo, durante 10 segundos) e mede quantos se perdem, quantos chegam atrasados, o ping e a variação. Perda acima de 1% já causa travadas em jogo e em chamada." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <StackPanel Orientation="Horizontal" Margin="0,14,0,0">
                  <TextBlock Text="Destino" Foreground="#8B93A1" FontSize="12.5" VerticalAlignment="Center" Margin="0,0,10,0"/>
                  <TextBox x:Name="TxtPingHost" Text="1.1.1.1" Width="240" ToolTip="Pode ser um IP ou um endereço, como o servidor do seu jogo. 1.1.1.1 é a Cloudflare."/>
                </StackPanel>
                <Grid x:Name="PerdaBarraLinha" Visibility="Collapsed" Margin="0,16,0,0">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <ProgressBar x:Name="PerdaBarra" Style="{StaticResource Barra}" Height="6" Maximum="100" VerticalAlignment="Center" Foreground="{DynamicResource Ouro}"/>
                  <TextBlock x:Name="PerdaFase" Grid.Column="1" Text="" MinWidth="200" TextAlignment="Right" FontSize="12" Foreground="#8B93A1" VerticalAlignment="Center" Margin="12,0,0,0"/>
                </Grid>
                <UniformGrid x:Name="PerdaGrade" Columns="4" Margin="0,16,0,0" Visibility="Collapsed"/>
                <Border x:Name="PerdaGrafBorda" Visibility="Collapsed" Height="74" CornerRadius="10" Background="#0B0C0F" Padding="10,8" Margin="0,2,0,0">
                  <UniformGrid x:Name="PerdaGraf" Rows="1"/>
                </Border>
                <TextBlock x:Name="PerdaLegenda" Visibility="Collapsed" Text="Cada barra é um pacote, na ordem em que saiu: azul chegou, amarelo chegou atrasado, vermelho se perdeu." FontSize="11.5" Foreground="#7D8594" HorizontalAlignment="Center" Margin="0,8,0,0"/>
                <Border x:Name="PerdaVeredito" CornerRadius="10" Padding="14,12" Margin="0,12,0,0" Background="#20242B" Visibility="Collapsed">
                  <TextBlock x:Name="TxtPerdaVeredito" Text="" FontSize="13.5" TextWrapping="Wrap" TextAlignment="Center"/>
                </Border>
                <Rectangle Height="1" Fill="#23272F" Margin="0,20,0,18"/>
                <DockPanel>
                  <Button x:Name="BtnRota" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Analisar o caminho" VerticalAlignment="Center" Margin="16,0,0,0"/>
                  <StackPanel>
                    <TextBlock Text="Onde está a perda?" Style="{StaticResource Secao}" FontSize="15"/>
                    <TextBlock Text="Descobre cada roteador entre você e o destino e testa todos ao mesmo tempo (uns 30 segundos). Perda que começa num salto e continua até o fim é real. Perda só num salto do meio é aquele roteador ignorando o teste, e não afeta você." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Grid x:Name="RotaBarraLinha" Visibility="Collapsed" Margin="0,16,0,0">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <ProgressBar x:Name="RotaBarra" Style="{StaticResource Barra}" Height="6" Maximum="100" VerticalAlignment="Center" Foreground="{DynamicResource Ouro}"/>
                  <TextBlock x:Name="RotaFase" Grid.Column="1" Text="" MinWidth="200" TextAlignment="Right" FontSize="12" Foreground="#8B93A1" VerticalAlignment="Center" Margin="12,0,0,0"/>
                </Grid>
                <StackPanel x:Name="RotaLista" Margin="0,12,0,0"/>
                <Border x:Name="RotaVeredito" CornerRadius="10" Padding="14,12" Margin="0,8,0,0" Background="#20242B" Visibility="Collapsed">
                  <TextBlock x:Name="TxtRotaVeredito" Text="" FontSize="13.5" TextWrapping="Wrap" TextAlignment="Center"/>
                </Border>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="DNS" Style="{StaticResource Secao}"/>
                <TextBlock x:Name="TxtDnsAtual" Text="" Foreground="#8B93A1" FontSize="12.5" Margin="0,4,0,12" TextWrapping="Wrap"/>
                <WrapPanel>
                  <Button x:Name="BtnDnsCf" Style="{StaticResource Btn}" Content="Usar Cloudflare (1.1.1.1)"/>
                  <Button x:Name="BtnDnsGoogle" Style="{StaticResource Btn}" Content="Usar Google (8.8.8.8)"/>
                  <Button x:Name="BtnDnsAuto" Style="{StaticResource Btn}" Content="Voltar ao automático"/>
                  <Button x:Name="BtnDnsFlush" Style="{StaticResource Btn}" Content="Limpar cache de DNS"/>
                </WrapPanel>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== PERFIS ========== -->
          <StackPanel x:Name="PagPerfis" Visibility="Collapsed">
            <TextBlock Text="Meu perfil" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Seu nível, suas conquistas, a aparência do app e os perfis de otimização." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}" Padding="0" ClipToBounds="True">
              <Grid>
                <Grid.RowDefinitions>
                  <RowDefinition Height="118"/>
                  <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>
                <Border CornerRadius="16,16,0,0" Background="{DynamicResource BannerPerfil}"/>
                <Grid Grid.Row="1" Margin="28,-58,28,24">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                  </Grid.ColumnDefinitions>
                  <Grid Width="116" Height="116" VerticalAlignment="Top">
                    <Ellipse Fill="#16191E"/>
                    <Ellipse x:Name="PerfAvatar" Margin="5" Fill="{StaticResource Ouro}"/>
                    <TextBlock x:Name="PerfIniciais" Text="M" FontSize="44" FontWeight="Bold" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Grid>
                  <StackPanel Grid.Column="1" Margin="22,64,0,0">
                    <TextBlock x:Name="PerfNome" Text="" FontSize="26" FontWeight="Bold"/>
                    <StackPanel Orientation="Horizontal" Margin="0,6,0,0">
                      <Border CornerRadius="8" Padding="10,3" Background="#2E2716">
                        <TextBlock x:Name="PerfNivel" Text="Nível 1" FontWeight="Bold" Foreground="#E5B256" FontSize="12.5"/>
                      </Border>
                      <TextBlock x:Name="PerfDesde" Text="" Foreground="#8B93A1" FontSize="12.5" VerticalAlignment="Center" Margin="12,0,0,0"/>
                    </StackPanel>
                    <ProgressBar x:Name="PerfXp" Style="{StaticResource Barra}" Width="320" HorizontalAlignment="Left" Margin="0,12,0,0" Maximum="100"/>
                    <TextBlock x:Name="PerfXpTexto" Text="" Foreground="#6E7684" FontSize="11.5" Margin="0,5,0,0"/>
                    <WrapPanel x:Name="PerfBadges" Margin="0,14,0,0"/>
                  </StackPanel>
                  <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Top" Margin="0,66,0,0">
                    <Button x:Name="BtnPerfFoto" Style="{StaticResource Btn}" Content="Trocar foto"/>
                    <Button x:Name="BtnPerfNome" Style="{StaticResource Btn}" Content="Editar nome" Margin="0"/>
                  </StackPanel>
                </Grid>
              </Grid>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Aparência" Style="{StaticResource Secao}"/>
                <TextBlock Text="Escolha o tema e a cor do app. Troca na hora." Foreground="#8B93A1" FontSize="12.5" Margin="0,4,0,14"/>
                <TextBlock Text="Tema" Style="{StaticResource Rotulo}" Margin="0,0,0,8" Visibility="Collapsed"/>
                <WrapPanel Margin="0,0,0,16" Visibility="Collapsed">
                  <RadioButton x:Name="TemaEscuro" Style="{StaticResource Pilula}" GroupName="Tema" Content="Escuro" Tag="escuro"/>
                  <RadioButton x:Name="TemaClaro" Style="{StaticResource Pilula}" GroupName="Tema" Content="Claro" Tag="claro"/>
                </WrapPanel>
                <DockPanel Margin="0,0,0,16">
                  <CheckBox x:Name="ChkCorModo" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Cor acompanha o modo" FontSize="13.5" FontWeight="SemiBold"/>
                    <TextBlock Text="Economia verde, Equilíbrio azul Cloud, Desempenho amarelo, Turbo vermelho e Gamer RGB." Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                </DockPanel>
                <TextBlock Text="Cor fixa (quando a cor não acompanha o modo)" Style="{StaticResource Rotulo}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <RadioButton x:Name="CorCloud" Style="{StaticResource Amostra}" Tag="#2F8CFE" ToolTip="Cloud (padrão)"/>
                  <RadioButton x:Name="CorOuro" Style="{StaticResource Amostra}" Tag="#D9A442" ToolTip="Ouro"/>
                  <RadioButton x:Name="CorCiano" Style="{StaticResource Amostra}" Tag="#22C3DD" ToolTip="Ciano"/>
                  <RadioButton x:Name="CorEsmeralda" Style="{StaticResource Amostra}" Tag="#2FC97D" ToolTip="Esmeralda"/>
                  <RadioButton x:Name="CorRubi" Style="{StaticResource Amostra}" Tag="#E5485F" ToolTip="Rubi"/>
                  <RadioButton x:Name="CorRoxo" Style="{StaticResource Amostra}" Tag="#9B6BFF" ToolTip="Roxo"/>
                </WrapPanel>
                <TextBlock Text="O Modo Gamer usa sempre o visual RGB próprio." Foreground="#6E7684" FontSize="11.5" Margin="0,12,0,0"/>
                <DockPanel Margin="0,16,0,0">
                  <CheckBox x:Name="ChkInicioWin" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Abrir junto com o Windows" FontSize="13.5" FontWeight="SemiBold"/>
                    <TextBlock x:Name="TxtInicioWin" Text="O Cloud Boost abre escondido na bandeja quando você entra no Windows. Assim, clicar no ícone mostra o app na hora." Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                </DockPanel>
                <StackPanel Margin="0,16,0,0">
                  <TextBlock Text="Estilo do app" FontSize="13.5" FontWeight="SemiBold"/>
                  <TextBlock Text="Apple: vidro e cinzas do macOS. Clássico: o visual original do Cloud Boost. Pixel art: fonte pixelada e cores retrô, como videogame antigo." Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,10"/>
                  <WrapPanel>
                    <RadioButton x:Name="EstApple" Style="{StaticResource Pilula}" GroupName="Estilo" Tag="apple" Content="Apple (Liquid Glass)"/>
                    <RadioButton x:Name="EstClassico" Style="{StaticResource Pilula}" GroupName="Estilo" Tag="classico" Content="Clássico"/>
                    <RadioButton x:Name="EstPixel" Style="{StaticResource Pilula}" GroupName="Estilo" Tag="pixel" Content="Pixel art"/>
                  </WrapPanel>
                  <WrapPanel x:Name="PaletaPixelLinha" Margin="0,10,0,0" Visibility="Collapsed">
                    <TextBlock Text="Cores do pixel art:" Foreground="#8B93A1" FontSize="12.5" VerticalAlignment="Center" Margin="0,0,10,0"/>
                    <RadioButton x:Name="PalSweetie" Style="{StaticResource Pilula}" GroupName="PaletaPixel" Tag="sweetie" Content="Sweetie 16"/>
                    <RadioButton x:Name="PalPico" Style="{StaticResource Pilula}" GroupName="PaletaPixel" Tag="pico8" Content="PICO-8"/>
                  </WrapPanel>
                  <TextBlock x:Name="TxtEstiloInfo" Text="" Foreground="#7D8594" FontSize="11.5" TextWrapping="Wrap" Margin="0,8,0,0"/>
                </StackPanel>
                <DockPanel Margin="0,16,0,0">
                  <CheckBox x:Name="ChkEfeitos" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Animações dos modos" FontSize="13.5" FontWeight="SemiBold"/>
                    <TextBlock Text="Plantinhas, ventinho, raios, chamas e brilhos. Aparecem por alguns segundos quando você troca de modo e depois param." Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                </DockPanel>
                <DockPanel Margin="0,16,0,0">
                  <CheckBox x:Name="ChkSugestoes" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Sugestões da Cloud IA no Painel" FontSize="13.5" FontWeight="SemiBold"/>
                    <TextBlock Text="Quando fizer sentido (bateria baixa, PC quente, memória cheia, DAW ou jogo aberto), aparece uma sugestão no Painel. Nada muda sem você clicar. Ligar de novo traz de volta as sugestões que você calou." Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                </DockPanel>
                <DockPanel Margin="0,16,0,0">
                  <CheckBox x:Name="ChkBandeja" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Continuar na bandeja ao fechar" FontSize="13.5" FontWeight="SemiBold"/>
                    <TextBlock Text="Fechando a janela, o Cloud Boost fica perto do relógio cuidando do PC (memória automática, jogos e ganhos) sem pesar. Para sair de vez: botão direito no ícone &gt; Sair." Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                </DockPanel>
              </StackPanel>
            </Border>
            <TextBlock Text="Atualizações" Style="{StaticResource Rotulo}" Margin="2,10,0,10"/>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <Button x:Name="BtnAtualizar" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Procurar atualização" Margin="0" VerticalAlignment="Center"/>
                <StackPanel Margin="0,0,16,0">
                  <TextBlock x:Name="TxtAtuTitulo" Text="Cloud Boost" FontSize="14" FontWeight="SemiBold"/>
                  <TextBlock x:Name="TxtAtuInfo" Text="" Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,3,0,0"/>
                </StackPanel>
              </DockPanel>
            </Border>
            <TextBlock Text="Relatório do PC" Style="{StaticResource Rotulo}" Margin="2,10,0,10"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnRelatorio" DockPanel.Dock="Right" Style="{StaticResource BtnOuro}" Content="Gerar relatório" Margin="0" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Como o Cloud Boost está funcionando neste PC" FontSize="14" FontWeight="SemiBold"/>
                    <TextBlock Text="Salva um arquivo na pasta Downloads com o PC, o que está ligado, os ganhos medidos e os erros, e já copia o texto. É só colar no WhatsApp de quem cuida do app. Não leva nome, senha nem arquivos seus." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,3,0,0"/>
                  </StackPanel>
                </DockPanel>
                <DockPanel x:Name="LinhaRelAuto" Margin="0,16,0,0">
                  <CheckBox x:Name="ChkRelAuto" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Enviar o relatório sozinho (programa de testes)" FontSize="13.5" FontWeight="SemiBold"/>
                    <TextBlock x:Name="TxtRelAuto" Text="Uma vez por dia o mesmo relatório vai direto para a equipe do Cloud Boost, sem você precisar fazer nada." Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                </DockPanel>
              </StackPanel>
            </Border>
            <TextBlock Text="Perfis de otimização" Style="{StaticResource Rotulo}" Margin="2,10,0,10"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Prontos" Style="{StaticResource Secao}" Margin="0,0,0,12"/>
                <WrapPanel>
                  <Button x:Name="BtnPerfRec" Style="{StaticResource Btn}" Content="Recomendado (dia a dia)"/>
                  <Button x:Name="BtnPerfMax" Style="{StaticResource Btn}" Content="Desempenho máximo (na tomada)"/>
                  <Button x:Name="BtnPerfOrig" Style="{StaticResource Btn}" Content="Windows original"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Meus perfis" Style="{StaticResource Secao}" Margin="0,0,0,12"/>
                <WrapPanel Margin="0,0,0,12">
                  <TextBox x:Name="TxtPerfNome" Width="240" Margin="0,0,8,0" ToolTip="Nome do perfil"/>
                  <Button x:Name="BtnPerfSalvar" Style="{StaticResource BtnOuro}" Content="Salvar ajustes atuais"/>
                  <Button x:Name="BtnPerfImport" Style="{StaticResource Btn}" Content="Importar arquivo"/>
                </WrapPanel>
                <StackPanel x:Name="PerfisPanel"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== RESTAURAÇÃO ========== -->
          <StackPanel x:Name="PagRestaurar" Visibility="Collapsed">
            <TextBlock Text="Central de Restauração" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Cada mudança que o app faz fica registrada aqui: como estava antes, como ficou, quando e se deu certo. Dá para desfazer uma por uma ou o conjunto inteiro." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock x:Name="RestResumo" Text="" FontSize="13.5" Foreground="#C9CED8" TextWrapping="Wrap" Margin="0,0,0,14"/>
                <WrapPanel>
                  <Button x:Name="BtnRestUndoAll" Style="{StaticResource BtnOuro}" Content="Desfazer todas as otimizações"/>
                  <Button x:Name="BtnRestPonto" Style="{StaticResource Btn}" Content="Criar ponto de restauração"/>
                  <Button x:Name="BtnRestRstrui" Style="{StaticResource Btn}" Content="Abrir Restauração do Sistema"/>
                  <Button x:Name="BtnRestExportar" Style="{StaticResource Btn}" Content="Exportar o registro"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <DockPanel Margin="2,6,0,10">
              <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
                <RadioButton x:Name="RestFiltroTudo" Style="{StaticResource Pilula}" Content="Tudo" IsChecked="True" GroupName="RestFiltro"/>
                <RadioButton x:Name="RestFiltroVolta" Style="{StaticResource Pilula}" Content="Dá para desfazer" GroupName="RestFiltro"/>
              </StackPanel>
              <TextBlock Text="Alterações registradas" Style="{StaticResource Rotulo}" VerticalAlignment="Center"/>
            </DockPanel>
            <StackPanel x:Name="DiarioPanel"/>
            <Border x:Name="HistAntigoCard" Style="{StaticResource Card}" Visibility="Collapsed">
              <StackPanel>
                <TextBlock Text="Histórico anterior" Style="{StaticResource Secao}" Margin="0,0,0,4"/>
                <TextBlock Text="Ações de antes da Central de Restauração. Para desfazer, use Otimizações ou o botão acima." Foreground="#8B93A1" FontSize="12.5" Margin="0,0,0,12"/>
                <StackPanel x:Name="HistPanel"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <StackPanel x:Name="PagBench" Visibility="Collapsed">
            <TextBlock Text="Benchmark" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Testes reais do processador, da memória e do disco, medidos agora neste PC. Cada resultado guarda as condições do teste e é comparado com a sua referência (o primeiro teste, ou o que você escolher)." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="BtnBenchCpu" Style="{StaticResource Btn}" Content="Só processador"/>
                    <Button x:Name="BtnBenchRam" Style="{StaticResource Btn}" Content="Só memória"/>
                    <Button x:Name="BtnBenchDisco" Style="{StaticResource Btn}" Content="Só disco"/>
                    <Button x:Name="BtnBenchTudo" Style="{StaticResource BtnOuro}" Content="Testar tudo" Margin="0"/>
                  </StackPanel>
                  <StackPanel Margin="0,0,16,0" VerticalAlignment="Center">
                    <TextBlock x:Name="BenchTitulo" Text="Pronto para testar" FontSize="16" FontWeight="SemiBold"/>
                    <TextBlock x:Name="BenchSub" Text="Leva uns 40 segundos. Para comparar de verdade, teste sempre do mesmo jeito: na tomada, no mesmo modo e com os mesmos programas abertos." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,3,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Grid x:Name="BenchBarraLinha" Visibility="Collapsed" Margin="0,14,0,0">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <ProgressBar x:Name="BenchBarra" Style="{StaticResource Barra}" Height="6" Maximum="100" VerticalAlignment="Center" Foreground="{DynamicResource Ouro}"/>
                  <TextBlock x:Name="BenchFase" Grid.Column="1" Text="" MinWidth="220" TextAlignment="Right" FontSize="12" Foreground="#8B93A1" VerticalAlignment="Center" Margin="12,0,0,0"/>
                </Grid>
              </StackPanel>
            </Border>
            <UniformGrid x:Name="BenchGrade" Columns="3" Margin="0,0,0,0"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Placa de vídeo" Style="{StaticResource Secao}"/>
                <TextBlock Text="A placa de vídeo não tem um teste sintético aqui de propósito: número de teste sintético quase nunca bate com o jogo. O jeito confiável é medir o FPS e o 1% low num jogo real, no mesmo trecho, antes e depois (Jogos &gt; FPS na tela)." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Testes anteriores" Style="{StaticResource Secao}" Margin="0,0,0,10"/>
                <StackPanel x:Name="BenchHist"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <StackPanel x:Name="PagHistDes" Visibility="Collapsed">
            <TextBlock Text="Histórico de desempenho" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Processador, memória e temperatura ao longo do tempo, em médias de 5 minutos. Usa a mesma medição do Monitor, sem custo extra: o app só guarda uma leitura a cada 10 segundos enquanto está aberto (inclusive na bandeja) e apaga o que passar de 30 dias." Style="{StaticResource Sub}"/>
            <StackPanel Orientation="Horizontal" Margin="2,0,0,12">
              <RadioButton x:Name="HistP24" Style="{StaticResource Pilula}" Content="24 horas" IsChecked="True" GroupName="HistPer"/>
              <RadioButton x:Name="HistP7" Style="{StaticResource Pilula}" Content="7 dias" GroupName="HistPer"/>
              <RadioButton x:Name="HistP30" Style="{StaticResource Pilula}" Content="30 dias" GroupName="HistPer"/>
            </StackPanel>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <StackPanel Orientation="Horizontal" Margin="0,0,0,12">
                  <Rectangle Width="12" Height="3" Fill="#5AA9F0" VerticalAlignment="Center" Margin="0,0,6,0"/><TextBlock Text="Processador (%)" FontSize="12" Foreground="#C9CED8" Margin="0,0,18,0"/>
                  <Rectangle Width="12" Height="3" Fill="#C08CF0" VerticalAlignment="Center" Margin="0,0,6,0"/><TextBlock Text="Memória (%)" FontSize="12" Foreground="#C9CED8" Margin="0,0,18,0"/>
                  <Rectangle Width="12" Height="3" Fill="#F0B429" VerticalAlignment="Center" Margin="0,0,6,0"/><TextBlock Text="Temperatura (°C)" FontSize="12" Foreground="#C9CED8"/>
                </StackPanel>
                <Grid Height="240">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="34"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                  <Grid>
                    <TextBlock Text="100" FontSize="10.5" Foreground="#6E7684" VerticalAlignment="Top" HorizontalAlignment="Right" Margin="0,-6,6,0"/>
                    <TextBlock Text="50" FontSize="10.5" Foreground="#6E7684" VerticalAlignment="Center" HorizontalAlignment="Right" Margin="0,0,6,0"/>
                    <TextBlock Text="0" FontSize="10.5" Foreground="#6E7684" VerticalAlignment="Bottom" HorizontalAlignment="Right" Margin="0,0,6,-6"/>
                  </Grid>
                  <Border Grid.Column="1" BorderBrush="#2A2E36" BorderThickness="0,0,0,1">
                    <Canvas x:Name="HistGrafico" ClipToBounds="True"/>
                  </Border>
                </Grid>
                <Grid Margin="34,6,0,0">
                  <TextBlock x:Name="HistIni" Text="" FontSize="11" Foreground="#6E7684" HorizontalAlignment="Left"/>
                  <TextBlock x:Name="HistFim" Text="agora" FontSize="11" Foreground="#6E7684" HorizontalAlignment="Right"/>
                </Grid>
              </StackPanel>
            </Border>
            <UniformGrid x:Name="HistResumo" Columns="4"/>
          </StackPanel>

          <!-- ========== VELOCIDADE ========== -->
          <StackPanel x:Name="PagVelocidade" Visibility="Collapsed">
            <TextBlock Text="Teste de velocidade" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Mede download, upload, ping e jitter pelos servidores da Cloudflare mais próximos de você." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}" Padding="30,26">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="300"/>
                </Grid.ColumnDefinitions>
                <Grid Width="380" Height="320" HorizontalAlignment="Center">
                  <Canvas x:Name="VelCanvas" Width="380" Height="320"/>
                  <Path x:Name="VelTrilho" Stroke="#20242B" StrokeThickness="18" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                  <Path x:Name="VelArco" Stroke="#D9A441" StrokeThickness="18" StrokeStartLineCap="Round" StrokeEndLineCap="Round">
                  </Path>
                  <Canvas Width="380" Height="320" IsHitTestVisible="False">
                    <Polygon x:Name="VelPonteiro" Points="190,184 190,176 300,180" Fill="#ECEEF2" RenderTransformOrigin="0,0">
                      <Polygon.RenderTransform><RotateTransform x:Name="VelGiro" CenterX="190" CenterY="180" Angle="150"/></Polygon.RenderTransform>
                    </Polygon>
                    <Ellipse Canvas.Left="180" Canvas.Top="170" Width="20" Height="20" Fill="#ECEEF2"/>
                  </Canvas>
                  <StackPanel VerticalAlignment="Bottom" HorizontalAlignment="Center" Margin="0,0,0,6">
                    <TextBlock x:Name="VelNumero" Text="0" FontSize="50" FontWeight="Bold" FontFamily="Cascadia Mono, Consolas" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="VelFase" Text="Pronto para testar" Style="{StaticResource Rotulo}" HorizontalAlignment="Center" Foreground="#E5B256"/>
                  </StackPanel>
                  <Button x:Name="BtnVelIniciar" Width="112" Height="112" Cursor="Hand" HorizontalAlignment="Center" VerticalAlignment="Center" Margin="0,40,0,0">
                    <Button.Template>
                      <ControlTemplate TargetType="Button">
                        <Grid>
                          <Ellipse x:Name="pulso" Fill="{DynamicResource Ouro}" RenderTransformOrigin="0.5,0.5" Opacity="0.35">
                            <Ellipse.RenderTransform><ScaleTransform x:Name="ps" ScaleX="1" ScaleY="1"/></Ellipse.RenderTransform>
                          </Ellipse>
                          <Ellipse x:Name="anel" Fill="{DynamicResource Ouro}" RenderTransformOrigin="0.5,0.5">
                            <Ellipse.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Ellipse.RenderTransform>
                            <Ellipse.Effect><DropShadowEffect BlurRadius="26" ShadowDepth="0" Opacity="0.55" Color="#D9A441"/></Ellipse.Effect>
                          </Ellipse>
                          <StackPanel HorizontalAlignment="Center" VerticalAlignment="Center" IsHitTestVisible="False">
                            <TextBlock Text="&#xE768;" FontFamily="{StaticResource Icones}" FontSize="22" Foreground="#17140E" HorizontalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                            <TextBlock Text="INICIAR" FontSize="17" FontWeight="Bold" Foreground="#17140E" HorizontalAlignment="Center" Margin="0,4,0,0"/>
                          </StackPanel>
                        </Grid>
                        <ControlTemplate.Triggers>
                          <Trigger Property="IsMouseOver" Value="True">
                            <Setter TargetName="anel" Property="RenderTransform">
                              <Setter.Value><ScaleTransform ScaleX="1.05" ScaleY="1.05"/></Setter.Value>
                            </Setter>
                          </Trigger>
                          <Trigger Property="IsPressed" Value="True">
                            <Setter TargetName="anel" Property="Opacity" Value="0.85"/>
                          </Trigger>
                        </ControlTemplate.Triggers>
                      </ControlTemplate>
                    </Button.Template>
                  </Button>
                </Grid>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                  <UniformGrid Columns="2">
                    <StackPanel Margin="0,0,0,18">
                      <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE896;" FontFamily="{StaticResource Icones}" FontSize="11" Foreground="#7D8594" Margin="0,3,6,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/><TextBlock Text="Download" Style="{StaticResource Rotulo}" VerticalAlignment="Center"/></StackPanel>
                      <StackPanel Orientation="Horizontal">
                        <TextBlock x:Name="VelDown" Text="-" FontSize="30" FontWeight="Bold"/>
                        <TextBlock Text="Mbps" Foreground="#8B93A1" FontSize="12" VerticalAlignment="Bottom" Margin="5,0,0,6"/>
                      </StackPanel>
                      <TextBlock Text="Receber: sites, vídeos e downloads." Foreground="#6E7684" FontSize="11" TextWrapping="Wrap" Margin="0,0,10,0"/>
                    </StackPanel>
                    <StackPanel Margin="0,0,0,18">
                      <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE898;" FontFamily="{StaticResource Icones}" FontSize="11" Foreground="#7D8594" Margin="0,3,6,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/><TextBlock Text="Upload" Style="{StaticResource Rotulo}" VerticalAlignment="Center"/></StackPanel>
                      <StackPanel Orientation="Horizontal">
                        <TextBlock x:Name="VelUp" Text="-" FontSize="30" FontWeight="Bold"/>
                        <TextBlock Text="Mbps" Foreground="#8B93A1" FontSize="12" VerticalAlignment="Bottom" Margin="5,0,0,6"/>
                      </StackPanel>
                      <TextBlock Text="Enviar: lives, chamadas e arquivos para a nuvem." Foreground="#6E7684" FontSize="11" TextWrapping="Wrap" Margin="0,0,10,0"/>
                    </StackPanel>
                    <StackPanel Margin="0">
                      <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE916;" FontFamily="{StaticResource Icones}" FontSize="11" Foreground="#7D8594" Margin="0,3,6,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/><TextBlock Text="Ping" Style="{StaticResource Rotulo}" VerticalAlignment="Center"/></StackPanel>
                      <StackPanel Orientation="Horizontal">
                        <TextBlock x:Name="VelPing" Text="-" FontSize="24" FontWeight="Bold"/>
                        <TextBlock Text="ms" Foreground="#8B93A1" FontSize="12" VerticalAlignment="Bottom" Margin="5,0,0,6"/>
                      </StackPanel>
                      <TextBlock Text="Tempo de resposta. Menor é melhor (jogos)." Foreground="#6E7684" FontSize="11" TextWrapping="Wrap" Margin="0,0,10,0"/>
                    </StackPanel>
                    <StackPanel Margin="0">
                      <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE9D9;" FontFamily="{StaticResource Icones}" FontSize="11" Foreground="#7D8594" Margin="0,3,6,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/><TextBlock Text="Jitter" Style="{StaticResource Rotulo}" VerticalAlignment="Center"/></StackPanel>
                      <StackPanel Orientation="Horizontal">
                        <TextBlock x:Name="VelJitter" Text="-" FontSize="24" FontWeight="Bold"/>
                        <TextBlock Text="ms" Foreground="#8B93A1" FontSize="12" VerticalAlignment="Bottom" Margin="5,0,0,6"/>
                      </StackPanel>
                      <TextBlock Text="Quanto o ping oscila. Menor = chamadas sem picotar." Foreground="#6E7684" FontSize="11" TextWrapping="Wrap" Margin="0,0,10,0"/>
                    </StackPanel>
                  </UniformGrid>
                  <Border Height="1" Background="#20242B" Margin="0,22,0,16"/>
                  <TextBlock x:Name="VelIsp" Text="Provedor: -" FontSize="13" TextWrapping="Wrap"/>
                  <TextBlock x:Name="VelLocal" Text="Servidor: -" FontSize="13" Foreground="#8B93A1" Margin="0,4,0,0" TextWrapping="Wrap"/>
                  <TextBlock x:Name="VelVeredito" Text="" FontSize="13" Foreground="#E5B256" Margin="0,12,0,0" TextWrapping="Wrap"/>
                  <WrapPanel x:Name="VelBomPara" Margin="0,10,0,0"/>
                  <Button x:Name="BtnVelDeNovo" Style="{StaticResource Btn}" Content="Testar de novo" HorizontalAlignment="Left" Margin="0,16,0,0" Visibility="Collapsed"/>
                </StackPanel>
              </Grid>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Últimos testes" Style="{StaticResource Secao}" Margin="0,0,0,12"/>
                <StackPanel x:Name="VelHist"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== JOGOS ========== -->
          <StackPanel x:Name="PagInputLag" Visibility="Collapsed">
            <TextBlock Text="Input lag" Style="{StaticResource Titulo}"/>
            <TextBlock Text="O atraso entre você mexer o mouse ou apertar a tecla e a tela mostrar. Cada ajuste aqui pode ser ligado e desligado à vontade: ligue, teste no jogo e compare." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Tela" Style="{StaticResource Secao}"/>
                <DockPanel Margin="0,10,0,0">
                  <Button x:Name="BtnHzMax" DockPanel.Dock="Right" Style="{StaticResource BtnOuro}" Content="Usar o máximo" VerticalAlignment="Center" Margin="16,0,0,0" Visibility="Collapsed"/>
                  <StackPanel>
                    <TextBlock x:Name="TxtHzTitulo" Text="Taxa de atualização da tela" FontSize="14.5" FontWeight="SemiBold"/>
                    <TextBlock x:Name="TxtHz" Text="Lendo a tela..." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
              </StackPanel>
            </Border>
            <StackPanel x:Name="InputLagPainel"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="O que nenhum programa resolve (e pesa mais)" Style="{StaticResource Secao}"/>
                <TextBlock Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,8,0,0" LineHeight="20" Text="• V-Sync ligado no jogo soma bastante atraso: desligue, ou use o modo de baixa latência do jogo.&#x0a;• Mouse a 125 Hz: mouses de jogo vão a 500 ou 1000 Hz, ajustados no programa do fabricante.&#x0a;• Mouse e teclado Bluetooth têm mais atraso que os com fio ou com receptor USB próprio.&#x0a;• Na internet, o atraso de jogo online é o ping: cabo em vez de Wi-Fi e a página Rede e ping."/>
              </StackPanel>
            </Border>
          </StackPanel>

          <StackPanel x:Name="PagJogos" Visibility="Collapsed">
            <TextBlock Text="Jogos" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Sua biblioteca da Steam e da Epic. Cada jogo pode ter o seu perfil (Competitivo, Desempenho, Equilibrado ou do seu jeito): ele é aplicado quando o jogo abre e desfeito quando fecha. O Latency Lab mede cada sessão." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}" BorderBrush="#4A4232" Background="#1E1B14">
              <StackPanel>
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <Border Width="44" Height="44" CornerRadius="22" Background="{StaticResource Ouro}" VerticalAlignment="Top" Margin="0,0,16,0">
                    <TextBlock Text="&#xE90F;" FontFamily="{StaticResource Icones}" FontSize="19" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                  </Border>
                  <StackPanel Grid.Column="1" VerticalAlignment="Center">
                    <TextBlock Text="Jogo não abre? Falta arquivo?" Style="{StaticResource Secao}"/>
                    <TextBlock x:Name="TxtJogoReparo" Text="Erros como &quot;VCRUNTIME140.dll não encontrado&quot;, &quot;d3dx9_43.dll&quot; ou &quot;xinput1_3.dll&quot; são peças do Windows que o jogo espera e não vieram junto. O Cloud Boost procura no registro do Windows quais arquivos faltaram e instala os pacotes oficiais da Microsoft que trazem eles." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                  <Button x:Name="BtnJogoReparo" Grid.Column="2" Style="{StaticResource BtnOuro}" Content="Procurar e corrigir" Margin="16,0,0,0" VerticalAlignment="Center"/>
                </Grid>
                <StackPanel x:Name="JogoReparoLista" Margin="60,10,0,0"/>
              </StackPanel>
            </Border>
            <WrapPanel x:Name="JogosPanel" Margin="0,0,-14,4"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <CheckBox x:Name="ChkFps" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Contador de FPS nos jogos" Style="{StaticResource Secao}"/>
                    <TextBlock Text="FPS, 1% low, processador, vídeo e temperatura no canto da tela. Usa o PresentMon (ferramenta oficial da Intel, baixada uma vez). Funciona em jogos em janela ou tela cheia sem borda." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Border Height="1" Background="#20242B" Margin="0,14,0,14"/>
                <DockPanel>
                  <CheckBox x:Name="ChkAutoJogo" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Otimizar sozinho quando um jogo abrir" Style="{StaticResource Secao}"/>
                    <TextBlock Text="Com o Cloud Boost aberto (mesmo fechado na bandeja), qualquer jogo da lista ganha prioridade alta e memória limpa assim que abre." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <WrapPanel Margin="0,16,0,0">
                  <Button x:Name="BtnJogoAdd" Style="{StaticResource Btn}" Content="Adicionar jogo (.exe)"/>
                  <Button x:Name="BtnFpsTeste" Style="{StaticResource Btn}" Content="Testar o contador"/>
                  <Button x:Name="BtnJogosAtualizar" Style="{StaticResource Btn}" Content="Procurar jogos de novo"/>
                </WrapPanel>
                <Grid Margin="0,12,0,0" Height="58">
                  <Rectangle RadiusX="12" RadiusY="12" Stroke="#3A404C" StrokeThickness="1.5" StrokeDashArray="5,4" Fill="#14161B"/>
                  <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" VerticalAlignment="Center">
                    <TextBlock Text="&#xE8B5;" FontFamily="{StaticResource Icones}" FontSize="16" Foreground="#E5B256" Margin="0,3,10,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                    <TextBlock Text="Ou arraste o .exe (ou o atalho) do jogo e solte em qualquer lugar desta janela" FontSize="13" Foreground="#AAB1BD" VerticalAlignment="Center"/>
                  </StackPanel>
                </Grid>
                <TextBlock x:Name="TxtFpsStatus" Text="" Foreground="#8B93A1" FontSize="12.5" Margin="0,10,0,0" TextWrapping="Wrap"/>
                <Border Height="1" Background="#20242B" Margin="0,14,0,14"/>
                <TextBlock Text="Posição do contador" Style="{StaticResource Secao}"/>
                <TextBlock Text="Escolha um canto ou arraste com o mouse para onde quiser. Atalhos que funcionam no meio do jogo: Ctrl + Shift + F mostra ou esconde; Ctrl + Shift + F7 move com o mouse (dois cliques fixa); Ctrl + Shift + F8 e F9 deixam mais ou menos transparente; Ctrl + Shift + F10 e F11 diminuem ou aumentam." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,12"/>
                <WrapPanel>
                  <Button x:Name="BtnOvSE" Style="{StaticResource Btn}" Tag="se" ToolTip="Canto superior esquerdo" Padding="12,9"><TextBlock Text="↖" FontFamily="Segoe UI Symbol" FontSize="15"/></Button>
                  <Button x:Name="BtnOvSD" Style="{StaticResource Btn}" Tag="sd" ToolTip="Canto superior direito" Padding="12,9"><TextBlock Text="↗" FontFamily="Segoe UI Symbol" FontSize="15"/></Button>
                  <Button x:Name="BtnOvIE" Style="{StaticResource Btn}" Tag="ie" ToolTip="Canto inferior esquerdo" Padding="12,9"><TextBlock Text="↙" FontFamily="Segoe UI Symbol" FontSize="15"/></Button>
                  <Button x:Name="BtnOvID" Style="{StaticResource Btn}" Tag="id" ToolTip="Canto inferior direito" Padding="12,9"><TextBlock Text="↘" FontFamily="Segoe UI Symbol" FontSize="15"/></Button>
                  <Button x:Name="BtnOvMover" Style="{StaticResource BtnOuro}">
                    <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE7C2;" FontFamily="{StaticResource Icones}" Margin="0,3,8,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/><TextBlock x:Name="TxtOvMover" Text="Mover com o mouse" VerticalAlignment="Center"/></StackPanel>
                  </Button>
                  <Button x:Name="BtnOvEsconder" Style="{StaticResource Btn}">
                    <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE711;" FontFamily="{StaticResource Icones}" Margin="0,3,8,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/><TextBlock Text="Esconder agora" VerticalAlignment="Center"/></StackPanel>
                  </Button>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Latency Lab: suas sessões de jogo" Style="{StaticResource Secao}" HorizontalAlignment="Center"/>
                <TextBlock Text="Cada jogo da lista é medido do começo ao fim. 1% low é o FPS nos piores momentos: quanto mais perto do FPS médio, mais liso. Engasgos são quadros que demoraram mais que o dobro do normal (aquela travadinha que dá para sentir)." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" TextAlignment="Center" Margin="0,4,0,12"/>
                <StackPanel x:Name="LabLista"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== FORMATAÇÃO ========== -->
          <StackPanel x:Name="PagFormatacao" Visibility="Collapsed">
            <TextBlock Text="Formatação guiada" Style="{StaticResource Titulo}"/>
            <TextBlock Text="O passo a passo para formatar do jeito certo, sem perder nada. A Cloud IA olha o seu PC e adapta cada etapa." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}" BorderBrush="#4A4232">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="Auto"/>
                  <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <Border Width="42" Height="42" CornerRadius="21" Background="{StaticResource Ouro}" VerticalAlignment="Top">
                  <TextBlock Text="&#xE99A;" FontFamily="{StaticResource Icones}" FontSize="20" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
                </Border>
                <StackPanel Grid.Column="1" Margin="16,0,0,0">
                  <TextBlock Text="Cloud IA" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                  <TextBlock x:Name="FormIa" Text="Analisando o seu PC..." FontSize="13.5" TextWrapping="Wrap" Margin="0,4,0,0" LineHeight="20"/>
                </StackPanel>
              </Grid>
            </Border>
            <DockPanel Margin="2,4,0,12">
              <TextBlock x:Name="FormProgresso" DockPanel.Dock="Right" Text="" Foreground="#E5B256" FontWeight="SemiBold"/>
              <TextBlock Text="Etapas" Style="{StaticResource Rotulo}"/>
            </DockPanel>
            <StackPanel x:Name="FormPanel"/>
          </StackPanel>

        </Grid>
      </ScrollViewer>

      <Border x:Name="FaixaRGB" Height="3" VerticalAlignment="Top" Visibility="Collapsed" IsHitTestVisible="False"/>

      <!-- ===== Painel de tarefa em andamento (manutenção, instalação) ===== -->
      <Border x:Name="JobPanel" Grid.Row="1" Visibility="Collapsed" Background="#14161B" BorderBrush="#23272F" BorderThickness="0,1,0,0" Padding="40,14,40,16">
        <StackPanel>
          <DockPanel>
            <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
              <Button x:Name="BtnJobLog" Style="{StaticResource BtnLink}" Content="Mostrar detalhes" Margin="0,0,16,0"/>
              <Button x:Name="BtnJobFechar" Style="{StaticResource BtnLink}" Content="Fechar" Visibility="Collapsed"/>
            </StackPanel>
            <Grid Width="22" Height="22" Margin="0,0,12,0">
              <Path x:Name="JobSpinner" Data="M 11,2 A 9,9 0 1 1 2,11" Stroke="#E5B256" StrokeThickness="2.6" StrokeStartLineCap="Round" StrokeEndLineCap="Round" RenderTransformOrigin="0.5,0.5">
                <Path.RenderTransform>
                  <RotateTransform x:Name="JobGiro" Angle="0"/>
                </Path.RenderTransform>
              </Path>
              <TextBlock x:Name="JobOk" Text="&#xE73E;" FontFamily="{StaticResource Icones}" FontSize="17" Foreground="#3DD68C" Visibility="Collapsed" HorizontalAlignment="Center" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
            </Grid>
            <StackPanel VerticalAlignment="Center">
              <TextBlock x:Name="JobTitulo" Text="" FontSize="14" FontWeight="SemiBold"/>
              <TextBlock x:Name="JobLinha" Text="" FontSize="12" Foreground="#8B93A1" TextTrimming="CharacterEllipsis"/>
            </StackPanel>
          </DockPanel>
          <Grid x:Name="JobBarraLinha" Visibility="Collapsed" Margin="34,10,0,0">
            <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            <ProgressBar x:Name="JobBarra" Style="{StaticResource Barra}" Height="6" Maximum="100" VerticalAlignment="Center" Foreground="{DynamicResource Ouro}"/>
            <TextBlock x:Name="JobPct" Grid.Column="1" Text="0%" MinWidth="44" Margin="12,0,0,0" TextAlignment="Right" FontSize="13" FontWeight="SemiBold" Foreground="#ECEEF2" VerticalAlignment="Center"/>
          </Grid>
          <TextBox x:Name="JobLog" Visibility="Collapsed" Height="170" Margin="0,12,0,0" IsReadOnly="True" FontFamily="Cascadia Mono, Consolas" FontSize="12"
                   VerticalScrollBarVisibility="Auto" TextWrapping="NoWrap" Background="#0B0C0F"/>
        </StackPanel>
      </Border>

      <Border Grid.Row="2" Background="#121418" BorderBrush="#1D2026" BorderThickness="0,1,0,0" Padding="40,8">
        <TextBlock x:Name="TxtStatus" Text="Pronto." Foreground="#7D8594" FontSize="12"/>
      </Border>

      <!-- ===== Aviso flutuante (toast) ===== -->
      <Grid x:Name="Toast" Grid.RowSpan="3" HorizontalAlignment="Right" VerticalAlignment="Bottom" Margin="0,0,28,52" MaxWidth="420"
            Visibility="Collapsed" Opacity="0" IsHitTestVisible="False">
        <!-- sombra num fundo separado: o texto fica fora do efeito e continua nítido -->
        <Border CornerRadius="14" Background="#1C2027">
          <Border.Effect>
            <DropShadowEffect BlurRadius="30" ShadowDepth="6" Opacity="0.45" Color="#000000"/>
          </Border.Effect>
        </Border>
        <Border Padding="18,14" CornerRadius="14" Background="#1C2027" BorderBrush="#2E333D" BorderThickness="1">
          <StackPanel Orientation="Horizontal">
            <TextBlock x:Name="ToastIcone" Text="&#xE73E;" FontFamily="{StaticResource Icones}" FontSize="18" Foreground="#3DD68C" Margin="0,3,12,0" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
            <TextBlock x:Name="ToastTexto" Text="" FontSize="13.5" TextWrapping="Wrap" MaxWidth="340" VerticalAlignment="Center"/>
          </StackPanel>
        </Border>
      </Grid>
    </Grid>

    <!-- ===== Tela do Boost ===== -->
    <Grid x:Name="BoostOverlay" Grid.ColumnSpan="2" Visibility="Collapsed" Background="#D90B0C0F">
      <Grid Width="560" VerticalAlignment="Center" HorizontalAlignment="Center">
      <Border CornerRadius="22" Background="#16191E">
        <Border.Effect>
          <DropShadowEffect BlurRadius="60" ShadowDepth="0" Opacity="0.5" Color="#000000"/>
        </Border.Effect>
      </Border>
      <Border Padding="34,30" CornerRadius="22" Background="#16191E" BorderBrush="#4A4232" BorderThickness="1">
        <StackPanel>
          <StackPanel Orientation="Horizontal">
            <Border Width="46" Height="46" CornerRadius="14" Background="{StaticResource Ouro}">
              <TextBlock Text="&#xE945;" FontFamily="{StaticResource Icones}" FontSize="22" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Grayscale"/>
            </Border>
            <StackPanel Margin="16,0,0,0" VerticalAlignment="Center">
              <TextBlock x:Name="BoostTitulo" Text="Boost" FontSize="22" FontWeight="Bold"/>
              <TextBlock x:Name="BoostSub" Text="" FontSize="13" Foreground="#8B93A1"/>
            </StackPanel>
          </StackPanel>
          <ProgressBar x:Name="BoostBarra" Style="{StaticResource Barra}" Margin="0,24,0,0" Maximum="100"/>
          <TextBlock x:Name="BoostEtapa" Text="" FontSize="13" Foreground="#C9CED8" Margin="0,10,0,0"/>
          <Grid x:Name="BoostResultado" Visibility="Collapsed" Margin="0,22,0,0">
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="*"/>
            </Grid.ColumnDefinitions>
            <StackPanel>
              <TextBlock Text="Antes" Style="{StaticResource Rotulo}"/>
              <TextBlock x:Name="BoostAntes" Text="0" FontSize="34" FontWeight="Bold" Foreground="#8B93A1"/>
            </StackPanel>
            <StackPanel Grid.Column="1">
              <TextBlock Text="Depois" Style="{StaticResource Rotulo}"/>
              <TextBlock x:Name="BoostDepois" Text="0" FontSize="34" FontWeight="Bold" Foreground="#3DD68C"/>
            </StackPanel>
            <StackPanel Grid.Column="2">
              <TextBlock Text="Ajustes" Style="{StaticResource Rotulo}"/>
              <TextBlock x:Name="BoostQtd" Text="0" FontSize="34" FontWeight="Bold" Foreground="#E5B256"/>
            </StackPanel>
          </Grid>
          <Border Margin="0,18,0,0" MaxHeight="190" CornerRadius="12" Background="#101216" Padding="14,10">
            <ScrollViewer x:Name="BoostRolagem" VerticalScrollBarVisibility="Auto">
              <StackPanel x:Name="BoostLista"/>
            </ScrollViewer>
          </Border>
          <TextBlock x:Name="BoostNota" Text="" FontSize="12" Foreground="#8B93A1" TextWrapping="Wrap" Margin="0,14,0,0"/>
          <Button x:Name="BtnBoostOk" Style="{StaticResource BtnOuro}" Content="Concluir" HorizontalAlignment="Right" Margin="0,18,0,0" Padding="30,11" Visibility="Collapsed"/>
        </StackPanel>
      </Border>
      </Grid>
    </Grid>
    <Image x:Name="Transicao" Grid.ColumnSpan="2" Visibility="Collapsed" IsHitTestVisible="False" Stretch="Fill" RenderTransformOrigin="0.5,0.5"/>
    <Canvas x:Name="FxTela" Grid.Column="1" IsHitTestVisible="False" ClipToBounds="True"/>
    <Button x:Name="BtnTema" Visibility="Collapsed" Grid.Column="1" Panel.ZIndex="50" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,16,30,0" Width="38" Height="38" Cursor="Hand" ToolTip="Tema claro ou escuro (atalho: T)" Focusable="False">
      <Button.Template><ControlTemplate TargetType="Button"><ContentPresenter/></ControlTemplate></Button.Template>
      <Border x:Name="TemaPill" CornerRadius="19" Background="#181B21" BorderBrush="#2E333D" BorderThickness="1">
        <Grid>
          <TextBlock x:Name="IcoSol" Text="&#xE706;" FontFamily="{StaticResource Icones}" FontSize="17" Foreground="#F5B83D" HorizontalAlignment="Center" VerticalAlignment="Center" RenderTransformOrigin="0.5,0.5">
            <TextBlock.RenderTransform><TransformGroup><ScaleTransform ScaleX="1" ScaleY="1"/><RotateTransform Angle="0"/></TransformGroup></TextBlock.RenderTransform>
          </TextBlock>
          <TextBlock x:Name="IcoLua" Text="&#xE708;" FontFamily="{StaticResource Icones}" FontSize="16" Foreground="#9DB7FE" HorizontalAlignment="Center" VerticalAlignment="Center" RenderTransformOrigin="0.5,0.5">
            <TextBlock.RenderTransform><TransformGroup><ScaleTransform ScaleX="1" ScaleY="1"/><RotateTransform Angle="0"/></TransformGroup></TextBlock.RenderTransform>
          </TextBlock>
        </Grid>
      </Border>
    </Button>
    <Image x:Name="FxTema" Grid.ColumnSpan="2" Panel.ZIndex="999" IsHitTestVisible="False" Stretch="Fill" Visibility="Collapsed"/>
  </Grid>
</Window>
'@

if ($script:Estilo -eq 'pixel') { $script:XamlTexto = Convert-XamlPixel $script:XamlTexto }
# Grades com espaço entre os cartões: marcadas aqui, no texto, para o ajuste não precisar varrer a janela inteira
$script:GradesAuto = New-Object System.Collections.ArrayList
$script:XamlTexto = [regex]::Replace($script:XamlTexto, '<UniformGrid\b[^>]*>', {
    param($m)
    $t = $m.Value
    $mg = [regex]::Match($t, 'Margin="(-?[\d.]+),(-?[\d.]+),-([\d.]+),(-?[\d.]+)"')
    if (-not $mg.Success) { return $t }
    $nome = [regex]::Match($t, 'x:Name="([^"]+)"').Groups[1].Value
    if (-not $nome) { $nome = 'GradeAuto' + $script:GradesAuto.Count; $t = $t.Replace('<UniformGrid', '<UniformGrid x:Name="' + $nome + '"') }
    [void]$script:GradesAuto.Add(@($nome, [double]$mg.Groups[3].Value))
    return $t.Replace($mg.Value, ('Margin="{0},{1},0,{2}"' -f $mg.Groups[1].Value, $mg.Groups[2].Value, $mg.Groups[4].Value)) + ''
})
[xml]$script:Xaml = $script:XamlTexto
Add-Etapa 'antes_tela'
$script:W = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $script:Xaml))
Add-Etapa 'tela_montada'
$script:UI = @{}
$script:Xaml.SelectNodes('//*[@*[local-name()="Name"]]') | ForEach-Object {
    $n = $_.Attributes | Where-Object { $_.LocalName -eq 'Name' } | Select-Object -First 1
    if ($n) { $o = $script:W.FindName($n.Value); if ($o) { $script:UI[$n.Value] = $o } }
}
